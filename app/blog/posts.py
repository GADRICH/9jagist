"""Queries for blog posts."""

import re

import markdown as md
from markupsafe import Markup

from .db import get_db


def slugify(title: str) -> str:
    slug = re.sub(r"[^a-z0-9]+", "-", title.lower()).strip("-")
    return slug or "post"


def render(body_md: str) -> Markup:
    # Posts are written only by the site owner through the CLI, so the
    # Markdown (including any inline HTML) is trusted.
    return Markup(md.markdown(body_md, extensions=["fenced_code", "tables"]))


def list_posts() -> list[dict]:
    return get_db().execute(
        "SELECT slug, title, created_at FROM posts ORDER BY created_at DESC"
    ).fetchall()


def get_post(slug: str) -> dict | None:
    return get_db().execute(
        "SELECT slug, title, body_md, created_at FROM posts WHERE slug = %s", (slug,)
    ).fetchone()


def create_post(title: str, body_md: str, slug: str | None = None) -> str:
    slug = slug or slugify(title)
    conn = get_db()
    with conn.transaction():
        conn.execute(
            "INSERT INTO posts (slug, title, body_md) VALUES (%s, %s, %s)",
            (slug, title, body_md),
        )
    return slug


def delete_post(slug: str) -> bool:
    conn = get_db()
    with conn.transaction():
        return conn.execute("DELETE FROM posts WHERE slug = %s", (slug,)).rowcount > 0


def count_posts() -> int:
    return get_db().execute("SELECT count(*) AS n FROM posts").fetchone()["n"]
