-- 001_initial_schema.sql
-- Esquema inicial para MapaCamarasAR (escalable a toda Argentina)
-- Requiere PostgreSQL 15+ / Supabase con extensiones PostGIS, pgcrypto y pg_trgm

begin;

create extension if not exists postgis;
create extension if not exists pgcrypto;
create extension if not exists pg_trgm;

-- ============================================================================
-- 1. Perfiles y roles de usuario
-- ============================================================================
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  role text not null default 'user' check (role in ('user', 'moderator', 'admin')),
  created_at timestamptz not null default now()
);

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, display_name, role)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'display_name', split_part(new.email, '@', 1)),
    'user'
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

create or replace function public.is_moderator()
returns boolean
language sql
security definer
stable
set search_path = public
as $$
  select exists (
    select 1
    from public.profiles
    where id = auth.uid()
      and role in ('moderator', 'admin')
  );
$$;

-- ============================================================================
-- 2. Tabla principal de cámaras y radares
-- ============================================================================
create table if not exists public.cameras (
  id uuid primary key default gen_random_uuid(),
  legacy_id text unique,
  legacy_dup_id text,
  type text not null check (
    type in (
      'radar_velocidad',
      'semaforo',
      'fotomulta_mixta',
      'senda_peatonal',
      'carril_exclusivo',
      'otro'
    )
  ),
  status text not null default 'activa' check (
    status in ('activa', 'inactiva', 'en_mantenimiento')
  ),
  moderation_status text not null default 'pending' check (
    moderation_status in ('pending', 'approved', 'rejected')
  ),
  lat double precision not null check (lat between -56.0 and -21.0),
  lng double precision not null check (lng between -74.0 and -53.0),
  geom geography(Point, 4326) generated always as (
    ST_SetSRID(ST_MakePoint(lng, lat), 4326)::geography
  ) stored,
  province text not null,
  department text,
  locality text not null,
  neighborhood text,
  address text not null,
  route text,
  kilometer numeric(6,2),
  max_speed_kmh integer check (
    max_speed_kmh is null or (max_speed_kmh >= 10 and max_speed_kmh <= 160)
  ),
  direction text not null default 'todos' check (
    direction in ('ascendente', 'descendente', 'ambos', 'todos', 'unico')
  ),
  direction_detail text,
  -- Preparado para Etapa 2 (alertas GPS direccionales en modo conducción)
  heading_deg smallint check (
    heading_deg is null or (heading_deg >= 0 and heading_deg < 360)
  ),
  source text not null default 'Comunidad',
  equipment_series text[] not null default '{}',
  traffic_light_code text,
  notes text,
  confirmations_count integer not null default 0,
  submitted_by uuid references auth.users(id) on delete set null,
  reviewed_by uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  rejection_reason text,
  verified_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists trg_cameras_updated_at on public.cameras;
create trigger trg_cameras_updated_at
  before update on public.cameras
  for each row execute function public.set_updated_at();

-- ============================================================================
-- 3. Reportes y confirmaciones comunitarias
-- ============================================================================
create table if not exists public.camera_reports (
  id uuid primary key default gen_random_uuid(),
  camera_id uuid not null references public.cameras(id) on delete cascade,
  report_type text not null check (
    report_type in (
      'confirm_active',
      'removed',
      'wrong_speed',
      'wrong_location',
      'wrong_type',
      'other'
    )
  ),
  comment text,
  suggested_speed_kmh integer check (
    suggested_speed_kmh is null or (suggested_speed_kmh >= 10 and suggested_speed_kmh <= 160)
  ),
  status text not null default 'pending' check (
    status in ('pending', 'resolved', 'dismissed')
  ),
  reported_by uuid references auth.users(id) on delete set null,
  reviewed_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  resolved_at timestamptz
);

-- ============================================================================
-- 4. Índices geoespaciales, de sincronización y búsqueda
-- ============================================================================
create index if not exists idx_cameras_geom
  on public.cameras using gist (geom);

create index if not exists idx_cameras_sync
  on public.cameras (moderation_status, updated_at);

create index if not exists idx_cameras_location
  on public.cameras (province, department, locality);

create index if not exists idx_cameras_search_trgm
  on public.cameras using gin (
    (
      address || ' ' ||
      locality || ' ' ||
      coalesce(neighborhood, '') || ' ' ||
      coalesce(route, '')
    ) gin_trgm_ops
  );

create index if not exists idx_camera_reports_camera_status
  on public.camera_reports (camera_id, status);

-- ============================================================================
-- 5. Funciones RPC (geolocalización, sync delta y moderación)
-- ============================================================================
create or replace function public.get_cameras_nearby(
  p_lat double precision,
  p_lng double precision,
  p_radius_meters integer default 500,
  p_include_pending boolean default false
)
returns table (
  id uuid,
  legacy_id text,
  legacy_dup_id text,
  type text,
  status text,
  moderation_status text,
  lat double precision,
  lng double precision,
  province text,
  department text,
  locality text,
  neighborhood text,
  address text,
  route text,
  kilometer numeric(6,2),
  max_speed_kmh integer,
  direction text,
  direction_detail text,
  heading_deg smallint,
  source text,
  equipment_series text[],
  traffic_light_code text,
  notes text,
  confirmations_count integer,
  verified_at timestamptz,
  created_at timestamptz,
  updated_at timestamptz,
  distance_meters double precision
)
language sql
stable
security invoker
set search_path = public
as $$
  with origin as (
    select ST_SetSRID(ST_MakePoint(p_lng, p_lat), 4326)::geography as pt
  )
  select
    c.id,
    c.legacy_id,
    c.legacy_dup_id,
    c.type,
    c.status,
    c.moderation_status,
    c.lat,
    c.lng,
    c.province,
    c.department,
    c.locality,
    c.neighborhood,
    c.address,
    c.route,
    c.kilometer,
    c.max_speed_kmh,
    c.direction,
    c.direction_detail,
    c.heading_deg,
    c.source,
    c.equipment_series,
    c.traffic_light_code,
    c.notes,
    c.confirmations_count,
    c.verified_at,
    c.created_at,
    c.updated_at,
    ST_Distance(c.geom, o.pt) as distance_meters
  from public.cameras c
  cross join origin o
  where c.deleted_at is null
    and ST_DWithin(c.geom, o.pt, greatest(1, p_radius_meters))
    and (
      c.moderation_status = 'approved'
      or (p_include_pending and public.is_moderator() and c.moderation_status = 'pending')
    )
  order by distance_meters asc;
$$;

create or replace function public.get_cameras_delta(
  p_since timestamptz default null
)
returns table (
  id uuid,
  legacy_id text,
  legacy_dup_id text,
  type text,
  status text,
  moderation_status text,
  lat double precision,
  lng double precision,
  province text,
  department text,
  locality text,
  neighborhood text,
  address text,
  route text,
  kilometer numeric(6,2),
  max_speed_kmh integer,
  direction text,
  direction_detail text,
  heading_deg smallint,
  source text,
  equipment_series text[],
  traffic_light_code text,
  notes text,
  confirmations_count integer,
  submitted_by uuid,
  reviewed_by uuid,
  reviewed_at timestamptz,
  rejection_reason text,
  verified_at timestamptz,
  created_at timestamptz,
  updated_at timestamptz,
  deleted_at timestamptz
)
language sql
stable
security invoker
set search_path = public
as $$
  select
    c.id,
    c.legacy_id,
    c.legacy_dup_id,
    c.type,
    c.status,
    c.moderation_status,
    c.lat,
    c.lng,
    c.province,
    c.department,
    c.locality,
    c.neighborhood,
    c.address,
    c.route,
    c.kilometer,
    c.max_speed_kmh,
    c.direction,
    c.direction_detail,
    c.heading_deg,
    c.source,
    c.equipment_series,
    c.traffic_light_code,
    c.notes,
    c.confirmations_count,
    c.submitted_by,
    c.reviewed_by,
    c.reviewed_at,
    c.rejection_reason,
    c.verified_at,
    c.created_at,
    c.updated_at,
    c.deleted_at
  from public.cameras c
  where c.moderation_status = 'approved'
    and (
      (p_since is null and c.deleted_at is null)
      or (p_since is not null and c.updated_at > p_since)
    )
  order by c.updated_at asc;
$$;

create or replace function public.approve_camera(p_camera_id uuid)
returns public.cameras
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row public.cameras;
begin
  if not public.is_moderator() then
    raise exception 'Solo moderadores o administradores pueden aprobar cámaras.'
      using errcode = '42501';
  end if;

  update public.cameras
  set
    moderation_status = 'approved',
    reviewed_by = auth.uid(),
    reviewed_at = now(),
    verified_at = coalesce(verified_at, now()),
    rejection_reason = null
  where id = p_camera_id
  returning * into v_row;

  if v_row.id is null then
    raise exception 'Cámara % no encontrada.', p_camera_id
      using errcode = 'P0002';
  end if;

  return v_row;
end;
$$;

create or replace function public.reject_camera(
  p_camera_id uuid,
  p_reason text default null
)
returns public.cameras
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row public.cameras;
begin
  if not public.is_moderator() then
    raise exception 'Solo moderadores o administradores pueden rechazar cámaras.'
      using errcode = '42501';
  end if;

  update public.cameras
  set
    moderation_status = 'rejected',
    reviewed_by = auth.uid(),
    reviewed_at = now(),
    rejection_reason = nullif(trim(coalesce(p_reason, '')), '')
  where id = p_camera_id
  returning * into v_row;

  if v_row.id is null then
    raise exception 'Cámara % no encontrada.', p_camera_id
      using errcode = 'P0002';
  end if;

  return v_row;
end;
$$;

create or replace function public.confirm_camera(p_camera_id uuid)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_count integer;
begin
  if not exists (
    select 1
    from public.cameras
    where id = p_camera_id
      and moderation_status = 'approved'
      and deleted_at is null
  ) then
    raise exception 'Cámara % no disponible para confirmación.', p_camera_id
      using errcode = 'P0002';
  end if;

  insert into public.camera_reports (
    camera_id,
    report_type,
    status,
    reported_by,
    resolved_at
  )
  values (
    p_camera_id,
    'confirm_active',
    'resolved',
    auth.uid(),
    now()
  );

  update public.cameras
  set confirmations_count = confirmations_count + 1
  where id = p_camera_id
  returning confirmations_count into v_count;

  return v_count;
end;
$$;

grant execute on function public.get_cameras_nearby(double precision, double precision, integer, boolean) to anon, authenticated;
grant execute on function public.get_cameras_delta(timestamptz) to anon, authenticated;
grant execute on function public.approve_camera(uuid) to authenticated;
grant execute on function public.reject_camera(uuid, text) to authenticated;
grant execute on function public.confirm_camera(uuid) to anon, authenticated;

commit;
