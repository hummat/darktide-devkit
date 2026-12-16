#!/usr/bin/env python3
"""Export the backend item catalog Darktide caches in http_cache.db to JSON.

The game downloads the catalog at sign-in and stores the response in the `resources` table of
http_cache.db; the newest row whose url contains /items/versions/ is the current catalog.
"""

from __future__ import annotations

import argparse
import json
import os
import sqlite3
import sys
from contextlib import closing
from pathlib import Path
from typing import Any


def default_db() -> Path:
    """%APPDATA%\\Fatshark\\Darktide on Windows; the same folder in the Steam Proton prefix elsewhere."""
    if os.name == "nt":
        return Path(os.environ["APPDATA"]) / "Fatshark/Darktide/http_cache.db"
    return (
        Path.home()
        / ".local/share/Steam/steamapps/compatdata/1361210/pfx/drive_c/users/steamuser"
        / "AppData/Roaming/Fatshark/Darktide/http_cache.db"
    )


CATALOG_MARKER = "/items/versions/"


class CatalogError(Exception):
    pass


def read_catalog(db_path: Path) -> dict[str, Any]:
    """Return {"catalog_version", "source_url", "items"} from the newest cached catalog row."""
    if not db_path.is_file():
        raise CatalogError(f"{db_path} not found; pass --db or start Darktide once so it creates it")
    with closing(sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)) as connection:
        row = connection.execute(
            "SELECT url, body FROM resources WHERE url LIKE ? ORDER BY created_at DESC LIMIT 1",
            (f"%{CATALOG_MARKER}%",),
        ).fetchone()
    if row is None:
        raise CatalogError(f"{db_path} holds no item catalog; start Darktide once so it downloads one")
    url, body = row
    version = url.split(CATALOG_MARKER, 1)[1].split("/", 1)[0]
    return {"catalog_version": version, "source_url": url, "items": json.loads(body)}


def export(db_path: Path, out_path: Path | None) -> None:
    catalog = read_catalog(db_path)
    text = json.dumps(catalog, ensure_ascii=False, separators=(",", ":")) + "\n"
    if out_path is None:
        sys.stdout.write(text)
    else:
        out_path.write_text(text, encoding="utf-8")
    sys.stderr.write(
        f"Exported {len(catalog['items'])} items from catalog {catalog['catalog_version']}"
        f"{'' if out_path is None else f' to {out_path}'}\n"
    )


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Export the item catalog Darktide caches in http_cache.db.")
    commands = parser.add_subparsers(dest="command", required=True)
    export_parser = commands.add_parser("export", help="write the newest cached item catalog as JSON")
    db = default_db()
    export_parser.add_argument("--db", type=Path, default=db, help=f"http_cache.db (default: {db})")
    export_parser.add_argument("--out", type=Path, help="output JSON file (default: stdout)")
    args = parser.parse_args(argv)

    try:
        export(args.db, args.out)
    except CatalogError as error:
        sys.stderr.write(f"item_catalog: {error}\n")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
