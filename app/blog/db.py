"""One database connection per request, closed when the request ends."""

from pathlib import Path

import psycopg
from flask import Flask, current_app, g
from psycopg.rows import dict_row

SCHEMA = Path(__file__).with_name("schema.sql")


def get_db() -> psycopg.Connection:
    if "db" not in g:
        # autocommit: plain reads need no transaction; writes use conn.transaction().
        g.db = psycopg.connect(
            current_app.config["DB_CONNINFO"], autocommit=True, row_factory=dict_row
        )
    return g.db


def close_db(_exc=None) -> None:
    conn = g.pop("db", None)
    if conn is not None:
        conn.close()


def init_schema() -> None:
    conn = get_db()
    with conn.transaction():
        conn.execute(SCHEMA.read_text())


def init_app(app: Flask) -> None:
    app.teardown_appcontext(close_db)
