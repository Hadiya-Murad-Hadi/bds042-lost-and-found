"""Campus Lost & Found: a small Flask app that stores its items in PostgreSQL."""
import math
import os
import time
from pathlib import Path

import psycopg
from flask import Flask, abort, redirect, render_template, request, url_for

app = Flask(__name__)

DELAY_FILE = Path(__file__).with_name("RESPONSE_DELAY")
MAX_DELAY = 30

SCHEMA = """
CREATE TABLE IF NOT EXISTS items (
    id         SERIAL PRIMARY KEY,
    kind       TEXT NOT NULL CHECK (kind IN ('lost', 'found')),
    title      TEXT NOT NULL,
    place      TEXT NOT NULL,
    contact    TEXT NOT NULL,
    resolved   BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
)
"""


def read_delay(path=DELAY_FILE):
    """Seconds the home page waits. A missing or invalid value counts as 0."""
    try:
        value = float(Path(path).read_text().strip())
    except (OSError, ValueError):
        return 0.0
    if not math.isfinite(value):
        return 0.0
    return min(max(value, 0.0), MAX_DELAY)


# The file is baked into the image, so reading it once at start-up is enough.
RESPONSE_DELAY = read_delay()
schema_ready = False


def connect():
    """Open a connection, creating the table the first time it is needed."""
    global schema_ready
    conn = psycopg.connect(
        host=os.environ.get("DB_HOST", "localhost"),
        port=os.environ.get("DB_PORT", "5432"),
        dbname=os.environ.get("DB_NAME", "lostfound"),
        user=os.environ.get("DB_USER", "lostfound"),
        password=os.environ.get("DB_PASSWORD", ""),
        connect_timeout=3,
    )
    if not schema_ready:
        try:
            # The lock stops several pods from creating the table at once.
            conn.execute("SELECT pg_advisory_xact_lock(42)")
            conn.execute(SCHEMA)
            conn.commit()
        except psycopg.Error:
            conn.close()
            raise
        schema_ready = True
    return conn


@app.get("/")
def home():
    if RESPONSE_DELAY:
        time.sleep(RESPONSE_DELAY)
    with connect() as conn:
        items = conn.execute(
            "SELECT id, kind, title, place, contact, resolved, created_at "
            "FROM items ORDER BY resolved, created_at DESC LIMIT 50"
        ).fetchall()
    return render_template("index.html", items=items, pod=os.environ.get("HOSTNAME", "local"))


@app.post("/items")
def add_item():
    kind = request.form.get("kind", "")
    fields = [request.form.get(name, "").strip() for name in ("title", "place", "contact")]
    if kind not in ("lost", "found") or not all(0 < len(f) <= 100 for f in fields):
        abort(400, "Choose lost or found, and fill every field (100 characters at most).")
    with connect() as conn:
        conn.execute(
            "INSERT INTO items (kind, title, place, contact) VALUES (%s, %s, %s, %s)",
            (kind, *fields),
        )
    return redirect(url_for("home"))


@app.post("/items/<int:item_id>/resolve")
def resolve_item(item_id):
    with connect() as conn:
        conn.execute("UPDATE items SET resolved = TRUE WHERE id = %s", (item_id,))
    return redirect(url_for("home"))


@app.get("/healthz")
def healthz():
    """Used by the Kubernetes probes. Not delayed, so a slow home page stays in service."""
    return {"status": "ok", "response_delay": RESPONSE_DELAY}


@app.errorhandler(psycopg.OperationalError)
def database_unavailable(_error):
    return "The database is not reachable right now. Please try again shortly.", 503
