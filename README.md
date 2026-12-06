# Mapa de Cámaras y Radares — Argentina

Transformación de `mapaLP.html` (44 ubicaciones iniciales de La Plata y límite Berisso) en una aplicación multiplataforma (**Android, iOS y Escritorio**) construida con **Flutter**, respaldada por **PostgreSQL + PostGIS (Supabase)**, **caché offline en SQLite** y **moderación colaborativa**.

---

## Arquitectura del proyecto

```text
MapaCamarasLP/
├── mapaLP.html                          # Prototipo web original (conservado como referencia)
├── supabase/
│   ├── migrations/
│   │   ├── 001_initial_schema.sql       # PostGIS, profiles, cameras, camera_reports y RPCs
│   │   └── 002_rls_policies.sql         # Seguridad por fila (público, colaboradores y moderadores)
│   └── seed/
│       └── 001_la_plata_cameras.sql     # Seed idempotente con las 44 cámaras migradas
├── scripts/
│   ├── migrate_mapa_lp.py               # Migra mapaLP.html -> SQL + JSON seed + GeoJSON
│   └── import_csv_to_sql.py             # Importador masivo desde CSV para cualquier provincia
├── data/
│   ├── cameras_argentina.geojson        # Exportación estándar GeoJSON
│   └── plantilla_importacion.csv        # Plantilla para carga masiva de nuevos padrones
└── app/                                 # Aplicación Flutter (Android, iOS, macOS, Windows, Linux)
    ├── assets/seed/cameras_seed.json    # Base inicial embebida para arranque 100% offline
    ├── lib/
    │   ├── core/                        # Config, tema, provincias argentinas, geo_utils
    │   ├── domain/                      # Modelos inmutables y contrato de repositorio
    │   ├── data/                        # SQLite local, SeedLoader, Supabase datasource y repo offline-first
    │   ├── state/                       # Riverpod providers (filtros dinámicos, auth, sync)
    │   └── presentation/                # UI responsive (mapa con clustering, ficha, alta y moderación)
    └── test/                            # Tests unitarios de modelos y utilidades geoespaciales
```

---

## Decisiones de diseño clave

1. **Flutter (1 código nativo para Android, iOS, macOS, Windows y Linux)**:
   - UI adaptativa: barra lateral fija (`>= 900px`) en escritorio y `DraggableScrollableSheet` en móvil.
   - Clustering automático (`flutter_map_marker_cluster`) para escalar de 44 a miles de cámaras en todo el país sin degradar el rendimiento.
2. **Offline-First (SQLite + Supabase/PostGIS)**:
   - La app arranca al instante con los datos embebidos en `assets/seed/cameras_seed.json` cargados en SQLite.
   - Si hay red y Supabase está configurado, descarga únicamente cambios incrementales (`get_cameras_delta`) y sube sugerencias creadas sin conexión (`pending_submissions`).
   - En la primera etapa funciona incluso **sin configurar Supabase** (modo local offline).
3. **Moderación colaborativa segura (RLS)**:
   - Cualquier usuario puede sugerir cámaras (`moderation_status = 'pending'`), confirmar activas o reportar errores.
   - Un aviso automático alerta si ya hay otra cámara a menos de **35 metros** para evitar duplicados.
   - Solo usuarios con rol `moderator` o `admin` en `public.profiles` pueden aprobar, editar o rechazar sugerencias.
4. **Preparado para Etapa 2 (Modo conducción con alertas GPS)**:
   - La tabla `public.cameras` y el modelo `Camera` ya incluyen `heading_deg` (rumbo en grados), índice espacial `GIST (geom)` y la RPC `get_cameras_nearby(...)`.

---

## 1. Migración e importación masiva de datos

### Re-generar los archivos desde `mapaLP.html`
```bash
python3 scripts/migrate_mapa_lp.py
```

### Cargar cámaras masivamente desde CSV (toda Argentina)
Completá un CSV siguiendo las columnas de `data/plantilla_importacion.csv` y ejecutá:

```bash
# Validar y detectar duplicados (< 30 m) sin escribir archivos
python3 scripts/import_csv_to_sql.py data/mi_provincia.csv --dry-run

# Generar SQL para Supabase y actualizar el seed local + GeoJSON
python3 scripts/import_csv_to_sql.py data/mi_provincia.csv \
  --sql-out supabase/seed/002_mi_provincia.sql \
  --update-seed
```

---

## 2. Configurar la base de datos en Supabase (Gratis)

1. Creá un proyecto en [supabase.com](https://supabase.com).
2. En el **SQL Editor** de Supabase, ejecutá en este orden:
   - `supabase/migrations/001_initial_schema.sql`
   - `supabase/migrations/002_rls_policies.sql`
   - `supabase/seed/001_la_plata_cameras.sql`
3. Registrate una vez desde la app (o desde Authentication > Users en Supabase) y luego asignate rol de administrador ejecutando en el SQL Editor:
   ```sql
   update public.profiles
   set role = 'admin'
   where id = 'TU-USER-UUID';
   ```
4. Copiá tu `Project URL` y `anon public key` desde **Project Settings > API**.

---

## 3. Ejecutar la app Flutter (Android, iOS y Escritorio)

> El directorio `app/` contiene el código fuente Dart puro (`lib/`, `test/`, `pubspec.yaml`, `assets/`). Al generar los proyectos nativos con `flutter create`, Flutter conserva todo `lib/`, `test/` y `pubspec.yaml` y crea las carpetas `android/`, `ios/`, `macos/`, `windows/` y `linux/`.

### Paso inicial (una sola vez)
1. Instalá [Flutter SDK](https://docs.flutter.dev/get-started/install) (y Xcode para iOS/macOS o Android Studio para Android).
2. Generá los runners nativos y descargá dependencias:
   ```bash
   cd app
   flutter create --platforms=android,ios,macos,windows,linux --org ar.mapacamaras --project-name mapa_camaras_ar .
   flutter pub get
   ```
3. Agregá permisos de ubicación en los runners nativos generados:
   - **Android** (`android/app/src/main/AndroidManifest.xml`):
     ```xml
     <uses-permission android:name="android.permission.INTERNET" />
     <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
     <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
     ```
   - **iOS** (`ios/Runner/Info.plist`):
     ```xml
     <key>NSLocationWhenInUseUsageDescription</key>
     <string>Necesitamos tu ubicación para centrar el mapa y ayudarte a ubicar cámaras cercanas.</string>
     ```
   - **macOS** (`macos/Runner/DebugProfile.entitlements` y `Release.entitlements`):
     habilitar `com.apple.security.network.client` y `com.apple.security.personal-information.location`.

### Correr en modo Offline Local (sin configurar Supabase aún)
```bash
cd app
flutter run -d macos   # o windows, linux, android, ios
```

### Correr conectado a Supabase
```bash
cd app
flutter run \
  --dart-define=SUPABASE_URL=https://TU-PROYECTO.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=TU-ANON-KEY
```

### Ejecutar tests unitarios
```bash
cd app
flutter test
```

---

## Hoja de ruta — Etapa 2 (Alertas GPS en conducción)
1. Activar stream continuo de posición (`Geolocator.getPositionStream`) con `distanceFilter: 15`.
2. Calcular rumbo del vehículo (`pos.heading`) y comparar contra `heading_deg` y `direction` de las cámaras dentro de un radio dinámico (ej. 500 m en ciudad, 1000 m en ruta).
3. Emitir alerta sonora / TTS (`audioplayers` o `flutter_tts`) respetando umbral de velocidad (`pos.speed * 3.6 > maxSpeedKmh`).
