#!/usr/bin/env python3
"""
Importador masivo de cámaras desde archivos CSV hacia SQL idempotente para Supabase
y actualización opcional del seed JSON / GeoJSON del proyecto.

Uso:
  python3 scripts/import_csv_to_sql.py data/nuevo_lote.csv --sql-out supabase/seed/002_lote.sql
  python3 scripts/import_csv_to_sql.py data/plantilla_importacion.csv --dry-run
"""

from __future__ import annotations

import argparse
import csv
import json
import math
import sys
import uuid
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

ROOT_DIR = Path(__file__).resolve().parent.parent
DEFAULT_SEED_JSON = ROOT_DIR / "app" / "assets" / "seed" / "cameras_seed.json"
DEFAULT_GEOJSON = ROOT_DIR / "data" / "cameras_argentina.geojson"

VALID_PROVINCES = {
    "Buenos Aires",
    "CABA",
    "Catamarca",
    "Chaco",
    "Chubut",
    "Córdoba",
    "Corrientes",
    "Entre Ríos",
    "Formosa",
    "Jujuy",
    "La Pampa",
    "La Rioja",
    "Mendoza",
    "Misiones",
    "Neuquén",
    "Río Negro",
    "Salta",
    "San Juan",
    "San Luis",
    "Santa Cruz",
    "Santa Fe",
    "Santiago del Estero",
    "Tierra del Fuego",
    "Tucumán",
}

VALID_TYPES = {
    "radar_velocidad",
    "semaforo",
    "fotomulta_mixta",
    "senda_peatonal",
    "carril_exclusivo",
    "otro",
}

VALID_DIRECTIONS = {"ascendente", "descendente", "ambos", "todos", "unico"}

ARGENTINA_LAT_MIN, ARGENTINA_LAT_MAX = -56.0, -21.0
ARGENTINA_LNG_MIN, ARGENTINA_LNG_MAX = -74.0, -53.0


def haversine_meters(lat1: float, lng1: float, lat2: float, lng2: float) -> float:
    r = 6_371_000.0
    phi1 = math.radians(lat1)
    phi2 = math.radians(lat2)
    dphi = math.radians(lat2 - lat1)
    dlmb = math.radians(lng2 - lng1)
    a = (
        math.sin(dphi / 2.0) ** 2
        + math.cos(phi1) * math.cos(phi2) * math.sin(dlmb / 2.0) ** 2
    )
    return 2.0 * r * math.atan2(math.sqrt(a), math.sqrt(1.0 - a))


def sql_literal(value: Any) -> str:
    if value is None:
        return "NULL"
    if isinstance(value, bool):
        return "TRUE" if value else "FALSE"
    if isinstance(value, (int, float)):
        return str(value)
    if isinstance(value, list):
        if not value:
            return "ARRAY[]::text[]"
        escaped_items = ", ".join(sql_literal(v) for v in value)
        return f"ARRAY[{escaped_items}]::text[]"
    text = str(value).replace("'", "''")
    return f"'{text}'"


def load_existing_cameras(seed_path: Path) -> list[dict[str, Any]]:
    if not seed_path.exists():
        return []
    data = json.loads(seed_path.read_text(encoding="utf-8"))
    cameras = data.get("cameras", [])
    return cameras if isinstance(cameras, list) else []


def parse_csv_row(row: dict[str, str], row_num: int) -> dict[str, Any]:
    province = (row.get("province") or "").strip()
    if province not in VALID_PROVINCES:
        raise ValueError(
            f"Fila {row_num}: provincia inválida '{province}'. "
            f"Valores válidos: {', '.join(sorted(VALID_PROVINCES))}"
        )

    locality = (row.get("locality") or "").strip()
    address = (row.get("address") or "").strip()
    if not locality or not address:
        raise ValueError(f"Fila {row_num}: 'locality' y 'address' son obligatorios.")

    try:
        lat = float((row.get("lat") or "").strip().replace(",", "."))
        lng = float((row.get("lng") or "").strip().replace(",", "."))
    except ValueError as exc:
        raise ValueError(f"Fila {row_num}: lat/lng inválidos.") from exc

    if not (ARGENTINA_LAT_MIN <= lat <= ARGENTINA_LAT_MAX):
        raise ValueError(f"Fila {row_num}: lat {lat} fuera de Argentina.")
    if not (ARGENTINA_LNG_MIN <= lng <= ARGENTINA_LNG_MAX):
        raise ValueError(f"Fila {row_num}: lng {lng} fuera de Argentina.")

    cam_type = (row.get("type") or "").strip().lower()
    if cam_type not in VALID_TYPES:
        raise ValueError(
            f"Fila {row_num}: tipo inválido '{cam_type}'. "
            f"Válidos: {', '.join(sorted(VALID_TYPES))}"
        )

    direction = (row.get("direction") or "todos").strip().lower()
    if direction not in VALID_DIRECTIONS:
        raise ValueError(
            f"Fila {row_num}: sentido inválido '{direction}'. "
            f"Válidos: {', '.join(sorted(VALID_DIRECTIONS))}"
        )

    max_speed_raw = (row.get("max_speed_kmh") or "").strip()
    max_speed_kmh: int | None = None
    if max_speed_raw:
        max_speed_kmh = int(max_speed_raw)
        if not (10 <= max_speed_kmh <= 160):
            raise ValueError(f"Fila {row_num}: max_speed_kmh fuera de rango (10-160).")

    km_raw = (row.get("kilometer") or "").strip().replace(",", ".")
    kilometer = float(km_raw) if km_raw else None

    series_raw = (row.get("equipment_series") or "").strip()
    equipment_series = [
        s.strip() for s in series_raw.replace(";", "|").split("|") if s.strip()
    ]

    key = f"{province}|{locality}|{address}|{lat:.6f}|{lng:.6f}|{cam_type}"
    cam_id = str(uuid.uuid5(uuid.NAMESPACE_DNS, f"mapacamaras.ar/csv/{key}"))
    now_iso = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    return {
        "id": cam_id,
        "legacy_id": None,
        "legacy_dup_id": None,
        "type": cam_type,
        "status": "activa",
        "moderation_status": "approved",
        "lat": round(lat, 6),
        "lng": round(lng, 6),
        "province": province,
        "department": (row.get("department") or "").strip() or None,
        "locality": locality,
        "neighborhood": (row.get("neighborhood") or "").strip() or None,
        "address": address,
        "route": (row.get("route") or "").strip() or None,
        "kilometer": kilometer,
        "max_speed_kmh": max_speed_kmh,
        "direction": direction,
        "direction_detail": (row.get("direction_detail") or "").strip() or None,
        "heading_deg": None,
        "source": (row.get("source") or "").strip() or "Importación CSV",
        "equipment_series": equipment_series,
        "traffic_light_code": (row.get("traffic_light_code") or "").strip() or None,
        "notes": (row.get("notes") or "").strip() or None,
        "confirmations_count": 0,
        "verified_at": now_iso,
        "created_at": now_iso,
        "updated_at": now_iso,
        "deleted_at": None,
    }


def write_sql_insert(cameras: list[dict[str, Any]], sql_out: Path) -> None:
    sql_out.parent.mkdir(parents=True, exist_ok=True)
    columns = [
        "id",
        "type",
        "status",
        "moderation_status",
        "lat",
        "lng",
        "province",
        "department",
        "locality",
        "neighborhood",
        "address",
        "route",
        "kilometer",
        "max_speed_kmh",
        "direction",
        "direction_detail",
        "source",
        "equipment_series",
        "traffic_light_code",
        "notes",
        "verified_at",
    ]
    col_list = ", ".join(columns)
    lines = [
        f"-- Generado automáticamente por scripts/import_csv_to_sql.py",
        f"-- Registros listos para insertar: {len(cameras)}",
        "",
        "begin;",
        "",
    ]
    for cam in cameras:
        vals = ", ".join(sql_literal(cam[col]) for col in columns)
        lines.append(
            f"insert into public.cameras ({col_list})\n"
            f"values ({vals})\n"
            "on conflict (id) do nothing;"
        )
        lines.append("")
    lines.append("commit;")
    sql_out.write_text("\n".join(lines) + "\n", encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Importa cámaras desde un CSV hacia SQL de Supabase."
    )
    parser.add_argument("csv_path", type=Path, help="Ruta al archivo CSV de entrada")
    parser.add_argument(
        "--sql-out",
        type=Path,
        default=ROOT_DIR / "supabase" / "seed" / "002_imported_cameras.sql",
        help="Ruta del archivo SQL generado",
    )
    parser.add_argument(
        "--seed-json",
        type=Path,
        default=DEFAULT_SEED_JSON,
        help="Ruta al seed JSON existente para chequear duplicados",
    )
    parser.add_argument(
        "--dedup-meters",
        type=float,
        default=30.0,
        help="Radio en metros para detectar duplicados por cercanía (default: 30)",
    )
    parser.add_argument(
        "--update-seed",
        action="store_true",
        help="También agrega los registros nuevos al seed JSON y GeoJSON",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Valida y reporta duplicados sin escribir archivos",
    )
    args = parser.parse_args()

    if not args.csv_path.exists():
        print(f"ERROR: No se encuentra el archivo {args.csv_path}", file=sys.stderr)
        return 1

    existing = load_existing_cameras(args.seed_json)
    accepted: list[dict[str, Any]] = []
    skipped_dups: list[str] = []
    errors: list[str] = []

    with args.csv_path.open("r", encoding="utf-8-sig", newline="") as fh:
        reader = csv.DictReader(fh)
        for idx, row in enumerate(reader, start=2):
            # Permitir líneas comentadas con # en province
            if (row.get("province") or "").strip().startswith("#"):
                continue
            try:
                cam = parse_csv_row(row, idx)
            except ValueError as exc:
                errors.append(str(exc))
                continue

            dup_against: str | None = None
            for prev in existing + accepted:
                dist = haversine_meters(
                    cam["lat"], cam["lng"], float(prev["lat"]), float(prev["lng"])
                )
                if dist <= args.dedup_meters:
                    dup_against = (
                        f"{prev.get('address')} ({prev.get('locality')}) a {dist:.1f} m"
                    )
                    break

            if dup_against:
                skipped_dups.append(
                    f"Fila {idx} '{cam['address']}' omitida por posible duplicado con {dup_against}"
                )
                continue

            accepted.append(cam)

    if errors:
        print("Errores de validación encontrados:", file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    print(f"Registros válidos listos para importar: {len(accepted)}")
    print(f"Duplicados omitidos (<= {args.dedup_meters:.0f} m): {len(skipped_dups)}")
    for msg in skipped_dups:
        print(f"  * {msg}")

    if args.dry_run:
        print("Modo --dry-run: no se escribieron archivos.")
        return 0

    write_sql_insert(accepted, args.sql_out)
    print(f"SQL generado en: {args.sql_out}")

    if args.update_seed and accepted:
        merged = existing + accepted
        args.seed_json.parent.mkdir(parents=True, exist_ok=True)
        args.seed_json.write_text(
            json.dumps(
                {
                    "schema_version": 1,
                    "generated_at": datetime.now(timezone.utc).strftime(
                        "%Y-%m-%dT%H:%M:%SZ"
                    ),
                    "count": len(merged),
                    "cameras": merged,
                },
                ensure_ascii=False,
                indent=2,
            )
            + "\n",
            encoding="utf-8",
        )
        features = [
            {
                "type": "Feature",
                "id": c["id"],
                "geometry": {"type": "Point", "coordinates": [c["lng"], c["lat"]]},
                "properties": {k: v for k, v in c.items() if k not in {"lat", "lng"}},
            }
            for c in merged
        ]
        DEFAULT_GEOJSON.write_text(
            json.dumps(
                {
                    "type": "FeatureCollection",
                    "name": "camaras_argentina",
                    "features": features,
                },
                ensure_ascii=False,
                indent=2,
            )
            + "\n",
            encoding="utf-8",
        )
        print(f"Seed JSON y GeoJSON actualizados ({len(merged)} cámaras totales).")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
