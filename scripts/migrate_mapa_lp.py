#!/usr/bin/env python3
"""
Migra los 44 puntos originales de `mapaLP.html` al nuevo esquema multiplataforma
para toda Argentina y genera tres salidas sincronizadas:
  1. supabase/seed/001_la_plata_cameras.sql
  2. app/assets/seed/cameras_seed.json
  3. data/cameras_argentina.geojson
"""

from __future__ import annotations

import json
import re
import sys
import uuid
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

ROOT_DIR = Path(__file__).resolve().parent.parent
HTML_PATH = ROOT_DIR / "mapaLP.html"
SQL_OUT_PATH = ROOT_DIR / "supabase" / "seed" / "001_la_plata_cameras.sql"
JSON_OUT_PATH = ROOT_DIR / "app" / "assets" / "seed" / "cameras_seed.json"
GEOJSON_OUT_PATH = ROOT_DIR / "data" / "cameras_argentina.geojson"

ARGENTINA_LAT_MIN, ARGENTINA_LAT_MAX = -56.0, -21.0
ARGENTINA_LNG_MIN, ARGENTINA_LNG_MAX = -74.0, -53.0

SEED_TIMESTAMP = "2026-12-06T00:00:00Z"


def extract_js_array(html_text: str) -> list[dict[str, Any]]:
    """Extrae y parsea el bloque `const puntos = [ ... ];` desde mapaLP.html."""
    match = re.search(
        r"const\s+puntos\s*=\s*(\[\s*.*?\s*\]);",
        html_text,
        flags=re.DOTALL,
    )
    if not match:
        raise ValueError("No se encontró `const puntos = [...]` en mapaLP.html")

    raw_block = match.group(1)
    # Quitar comentarios de línea JS fuera de strings (las líneas de comentario en mapaLP empiezan con //)
    lines = []
    for line in raw_block.splitlines():
        stripped = line.lstrip()
        if stripped.startswith("//"):
            continue
        lines.append(line)
    cleaned = "\n".join(lines)

    # Convertir claves JS sin comillas en claves JSON con comillas dobles
    cleaned = re.sub(
        r'([{,]\s*)([a-zA-Z_][a-zA-Z0-9_]*)\s*:',
        r'\1"\2":',
        cleaned,
    )
    # Quitar posibles comas finales antes de ] o }
    cleaned = re.sub(r",(\s*[}\]])", r"\1", cleaned)

    data = json.loads(cleaned)
    if not isinstance(data, list):
        raise ValueError("El bloque `puntos` no se parseó como lista.")
    return data


def infer_department_and_locality(item: dict[str, Any]) -> tuple[str, str, str]:
    """Determina partido/departamento, localidad principal y barrio/detalle."""
    item_id = str(item["id"])
    zona = (item.get("zona") or "").strip()

    # #19 corresponde a Berisso / Villa Argüello (UTN)
    if item_id == "19":
        department = "Berisso"
        locality = "Villa Argüello"
    else:
        department = "La Plata"
        # Quitar paréntesis para inferir la localidad limpia
        base_zona = re.sub(r"\s*\([^)]*\)", "", zona).strip()
        if "/" in base_zona:
            first_part = base_zona.split("/", 1)[0].strip()
            # Si empieza por un barrio o zona amplia, mapear localidad
            if first_part in {"El Mondongo"}:
                locality = "La Plata"
            else:
                locality = first_part
        elif base_zona:
            locality = base_zona
        else:
            locality = "La Plata"

    neighborhood = zona
    return department, locality, neighborhood


def infer_type(item: dict[str, Any]) -> str:
    tipo = (item.get("tipo") or "").strip().lower()
    sentido = (item.get("sentido") or "").lower()
    fuente = (item.get("fuente") or "").lower()

    if tipo == "radar":
        return "radar_velocidad"
    if tipo == "fotomulta":
        if "velocidad" in sentido or "velocidad" in fuente or "giro" in fuente:
            return "fotomulta_mixta"
        return "semaforo"
    return "otro"


def infer_direction(sentido_raw: str) -> tuple[str, str]:
    text = sentido_raw.strip()
    lower = text.lower()

    if "ambos" in lower or "ambas" in lower:
        direction = "ambos"
    elif "descendente" in lower:
        direction = "descendente"
    elif "ascendente" in lower:
        direction = "ascendente"
    elif "todos" in lower:
        direction = "todos"
    else:
        direction = "unico"

    return direction, text


def extract_max_speed(sentido_raw: str) -> int | None:
    match = re.search(r"Máx\s*(\d+)", sentido_raw, flags=re.IGNORECASE)
    if match:
        return int(match.group(1))
    return None


def extract_equipment_series(fuente_raw: str) -> list[str]:
    match = re.search(r"Series?\s+([A-Za-z0-9_/\s-]+)", fuente_raw)
    if not match:
        return []
    raw_series = match.group(1)
    parts = [p.strip() for p in raw_series.split("/") if p.strip()]
    return parts


def extract_traffic_light_code(sentido_raw: str, fuente_raw: str) -> str | None:
    for text in (sentido_raw, fuente_raw):
        match = re.search(r"Semáforo\s*N°\s*(\d+)", text, flags=re.IGNORECASE)
        if match:
            return match.group(1)
    return None


def extract_route_and_km(address: str) -> tuple[str | None, float | None]:
    route_match = re.search(r"\b(R[NP]\s*\d+)\b", address, flags=re.IGNORECASE)
    route = route_match.group(1).upper().replace(" ", "") if route_match else None

    km_match = re.search(r"\bkm\s*(\d+(?:[.,]\d+)?)", address, flags=re.IGNORECASE)
    kilometer = float(km_match.group(1).replace(",", ".")) if km_match else None
    return route, kilometer


def clean_source(fuente_raw: str) -> str:
    # Mantener la fuente legible sin perder contexto, quitando solo redundancia de serie si hace falta
    text = (fuente_raw or "").strip()
    if not text:
        return "Relevamiento inicial La Plata"
    return text


def normalize_point(item: dict[str, Any]) -> dict[str, Any]:
    legacy_num = str(item["id"]).strip()
    legacy_id = f"lp-{legacy_num}"
    deterministic_uuid = str(
        uuid.uuid5(uuid.NAMESPACE_DNS, f"mapacamaras.ar/legacy/{legacy_id}")
    )

    lat = float(item["lat"])
    lng = float(item["lng"])
    if not (ARGENTINA_LAT_MIN <= lat <= ARGENTINA_LAT_MAX):
        raise ValueError(f"Latitud fuera de Argentina en {legacy_id}: {lat}")
    if not (ARGENTINA_LNG_MIN <= lng <= ARGENTINA_LNG_MAX):
        raise ValueError(f"Longitud fuera de Argentina en {legacy_id}: {lng}")

    department, locality, neighborhood = infer_department_and_locality(item)
    cam_type = infer_type(item)
    sentido_raw = (item.get("sentido") or "").strip()
    fuente_raw = (item.get("fuente") or "").strip()
    address = (item.get("dir") or "").strip()

    direction, direction_detail = infer_direction(sentido_raw)
    max_speed_kmh = extract_max_speed(sentido_raw)
    equipment_series = extract_equipment_series(fuente_raw)
    traffic_light_code = extract_traffic_light_code(sentido_raw, fuente_raw)
    route, kilometer = extract_route_and_km(address)

    return {
        "id": deterministic_uuid,
        "legacy_id": legacy_id,
        "legacy_dup_id": str(item["dup"]).strip() if item.get("dup") else None,
        "type": cam_type,
        "status": "activa",
        "moderation_status": "approved",
        "lat": round(lat, 6),
        "lng": round(lng, 6),
        "province": "Buenos Aires",
        "department": department,
        "locality": locality,
        "neighborhood": neighborhood,
        "address": address,
        "route": route,
        "kilometer": kilometer,
        "max_speed_kmh": max_speed_kmh,
        "direction": direction,
        "direction_detail": direction_detail,
        "heading_deg": None,
        "source": clean_source(fuente_raw),
        "equipment_series": equipment_series,
        "traffic_light_code": traffic_light_code,
        "notes": None,
        "confirmations_count": 0,
        "verified_at": SEED_TIMESTAMP,
        "created_at": SEED_TIMESTAMP,
        "updated_at": SEED_TIMESTAMP,
        "deleted_at": None,
    }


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


def write_sql_seed(cameras: list[dict[str, Any]], output_path: Path) -> None:
    output_path.parent.mkdir(parents=True, exist_ok=True)
    columns = [
        "id",
        "legacy_id",
        "legacy_dup_id",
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
        "heading_deg",
        "source",
        "equipment_series",
        "traffic_light_code",
        "notes",
        "confirmations_count",
        "verified_at",
        "created_at",
        "updated_at",
    ]

    lines = [
        "-- 001_la_plata_cameras.sql",
        "-- Generado automáticamente por scripts/migrate_mapa_lp.py",
        f"-- Fecha de generación: {datetime.now(timezone.utc).isoformat()}",
        f"-- Total de cámaras: {len(cameras)}",
        "",
        "begin;",
        "",
    ]

    col_list = ", ".join(columns)
    for cam in cameras:
        values = ", ".join(sql_literal(cam[col]) for col in columns)
        update_cols = [
            col for col in columns if col not in {"id", "legacy_id", "created_at"}
        ]
        set_clause = ", ".join(f"{col} = EXCLUDED.{col}" for col in update_cols)
        lines.append(
            f"insert into public.cameras ({col_list})\n"
            f"values ({values})\n"
            f"on conflict (legacy_id) do update set {set_clause};"
        )
        lines.append("")

    lines.append("commit;")
    output_path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def write_json_seed(cameras: list[dict[str, Any]], output_path: Path) -> None:
    output_path.parent.mkdir(parents=True, exist_ok=True)
    payload = {
        "schema_version": 1,
        "generated_at": SEED_TIMESTAMP,
        "count": len(cameras),
        "cameras": cameras,
    }
    output_path.write_text(
        json.dumps(payload, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )


def write_geojson(cameras: list[dict[str, Any]], output_path: Path) -> None:
    output_path.parent.mkdir(parents=True, exist_ok=True)
    features = []
    for cam in cameras:
        props = {k: v for k, v in cam.items() if k not in {"lat", "lng"}}
        features.append(
            {
                "type": "Feature",
                "id": cam["id"],
                "geometry": {
                    "type": "Point",
                    "coordinates": [cam["lng"], cam["lat"]],
                },
                "properties": props,
            }
        )
    collection = {
        "type": "FeatureCollection",
        "name": "camaras_argentina",
        "features": features,
    }
    output_path.write_text(
        json.dumps(collection, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )


def main() -> int:
    if not HTML_PATH.exists():
        print(f"ERROR: No existe {HTML_PATH}", file=sys.stderr)
        return 1

    html_text = HTML_PATH.read_text(encoding="utf-8")
    raw_points = extract_js_array(html_text)
    cameras = [normalize_point(p) for p in raw_points]

    write_sql_seed(cameras, SQL_OUT_PATH)
    write_json_seed(cameras, JSON_OUT_PATH)
    write_geojson(cameras, GEOJSON_OUT_PATH)

    by_type: dict[str, int] = {}
    with_speed = 0
    with_series = 0
    with_traffic_light = 0
    for cam in cameras:
        by_type[cam["type"]] = by_type.get(cam["type"], 0) + 1
        if cam["max_speed_kmh"] is not None:
            with_speed += 1
        if cam["equipment_series"]:
            with_series += 1
        if cam["traffic_light_code"] is not None:
            with_traffic_light += 1

    print(f"Migración completada: {len(cameras)} cámaras procesadas.")
    print(f"  Tipos: {by_type}")
    print(f"  Con velocidad máxima: {with_speed}")
    print(f"  Con series de equipo: {with_series}")
    print(f"  Con código de semáforo: {with_traffic_light}")
    print(f"  SQL seed: {SQL_OUT_PATH}")
    print(f"  JSON seed: {JSON_OUT_PATH}")
    print(f"  GeoJSON: {GEOJSON_OUT_PATH}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
