-- 002_rls_policies.sql
-- Políticas de Row Level Security (RLS) para consulta pública,
-- sugerencias colaborativas y flujo de moderación.

begin;

alter table public.profiles enable row level security;
alter table public.cameras enable row level security;
alter table public.camera_reports enable row level security;

-- ============================================================================
-- 1. Políticas para public.profiles
-- ============================================================================
drop policy if exists "Users can view own profile or moderators view all" on public.profiles;
create policy "Users can view own profile or moderators view all"
  on public.profiles
  for select
  to authenticated
  using (
    id = auth.uid()
    or public.is_moderator()
  );

drop policy if exists "Users can update own display_name" on public.profiles;
create policy "Users can update own display_name"
  on public.profiles
  for update
  to authenticated
  using (id = auth.uid())
  with check (
    id = auth.uid()
    and role = (select p.role from public.profiles p where p.id = auth.uid())
  );

-- ============================================================================
-- 2. Políticas para public.cameras
-- ============================================================================
drop policy if exists "Public can view approved cameras" on public.cameras;
create policy "Public can view approved cameras"
  on public.cameras
  for select
  to anon, authenticated
  using (
    (moderation_status = 'approved' and deleted_at is null)
    or (auth.uid() is not null and submitted_by = auth.uid())
    or public.is_moderator()
  );

drop policy if exists "Anyone can suggest pending cameras" on public.cameras;
create policy "Anyone can suggest pending cameras"
  on public.cameras
  for insert
  to anon, authenticated
  with check (
    (
      moderation_status = 'pending'
      and reviewed_by is null
      and reviewed_at is null
      and deleted_at is null
      and (submitted_by is null or submitted_by = auth.uid())
    )
    or public.is_moderator()
  );

drop policy if exists "Moderators can update cameras" on public.cameras;
create policy "Moderators can update cameras"
  on public.cameras
  for update
  to authenticated
  using (public.is_moderator())
  with check (public.is_moderator());

drop policy if exists "Moderators can delete cameras" on public.cameras;
create policy "Moderators can delete cameras"
  on public.cameras
  for delete
  to authenticated
  using (public.is_moderator());

-- ============================================================================
-- 3. Políticas para public.camera_reports
-- ============================================================================
drop policy if exists "Anyone can submit pending camera reports" on public.camera_reports;
create policy "Anyone can submit pending camera reports"
  on public.camera_reports
  for insert
  to anon, authenticated
  with check (
    status = 'pending'
    and reviewed_by is null
    and resolved_at is null
    and (reported_by is null or reported_by = auth.uid())
  );

drop policy if exists "Moderators or authors can view camera reports" on public.camera_reports;
create policy "Moderators or authors can view camera reports"
  on public.camera_reports
  for select
  to authenticated
  using (
    public.is_moderator()
    or reported_by = auth.uid()
  );

drop policy if exists "Moderators can update camera reports" on public.camera_reports;
create policy "Moderators can update camera reports"
  on public.camera_reports
  for update
  to authenticated
  using (public.is_moderator())
  with check (public.is_moderator());

drop policy if exists "Moderators can delete camera reports" on public.camera_reports;
create policy "Moderators can delete camera reports"
  on public.camera_reports
  for delete
  to authenticated
  using (public.is_moderator());

commit;
