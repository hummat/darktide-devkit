import contextlib
import io
import json
import sqlite3
import sys
import tempfile
import unittest
from contextlib import closing
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))

import item_catalog  # noqa: E402

SCHEMA = (
    "CREATE TABLE resources (resource_id INT64 PRIMARY KEY, url TEXT NOT NULL, headers TEXT, body BLOB, "
    "created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, max_age TIMESTAMP)"
)
OLD_URL = "https://cdn.example/items/versions/100/old.json"
NEW_URL = "https://cdn.example/items/versions/200/new.json"


class ItemCatalogTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.db = Path(self.tmp.name) / "http_cache.db"
        with closing(sqlite3.connect(self.db)) as connection:
            connection.execute(SCHEMA)
            connection.commit()

    def insert(self, resource_id, url, body, created_at):
        with closing(sqlite3.connect(self.db)) as connection:
            connection.execute(
                "INSERT INTO resources (resource_id, url, body, created_at) VALUES (?, ?, ?, ?)",
                (resource_id, url, body, created_at),
            )
            connection.commit()

    def test_export_writes_newest_catalog(self):
        self.insert(1, OLD_URL, json.dumps({"content/items/old": {}}).encode(), "2026-01-01 00:00:00")
        self.insert(2, NEW_URL, json.dumps({"content/items/traits/x": {"trait": "t"}}).encode(), "2026-02-01 00:00:00")
        # Newer non-catalog rows must not win.
        self.insert(3, "https://cdn.example/other/versions/300/x.json", b"{}", "2026-03-01 00:00:00")
        out = Path(self.tmp.name) / "catalog.json"

        with contextlib.redirect_stderr(io.StringIO()):
            status = item_catalog.main(["export", "--db", str(self.db), "--out", str(out)])

        self.assertEqual(status, 0)
        self.assertEqual(
            json.loads(out.read_text(encoding="utf-8")),
            {"catalog_version": "200", "source_url": NEW_URL, "items": {"content/items/traits/x": {"trait": "t"}}},
        )

    def test_export_fails_without_catalog_row(self):
        self.insert(1, "https://cdn.example/other/1.json", b"{}", "2026-01-01 00:00:00")
        out = Path(self.tmp.name) / "catalog.json"
        stderr = io.StringIO()

        with contextlib.redirect_stderr(stderr):
            status = item_catalog.main(["export", "--db", str(self.db), "--out", str(out)])

        self.assertEqual(status, 1)
        self.assertIn("holds no item catalog", stderr.getvalue())
        self.assertFalse(out.exists())


if __name__ == "__main__":
    unittest.main()
