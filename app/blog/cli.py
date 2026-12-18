"""Command-line tools, run on the server through Session Manager:

    blog-cli init-db
    blog-cli list-posts
    blog-cli create-post --title "My post" --file post.md
    cat post.md | blog-cli create-post --title "My post" --file -
    blog-cli delete-post my-post
"""

import click
import psycopg
from flask import Flask

from . import posts
from .db import init_schema

WELCOME = """\
This post lives in **PostgreSQL on Amazon RDS**, in a private subnet with no
public IP. The web server reads the database password from SSM Parameter Store
using its IAM role, so no secrets are stored on the server.

Add your own posts with `blog-cli create-post` from a Session Manager shell.
"""


def init_app(app: Flask) -> None:
    @app.cli.command("init-db")
    def init_db() -> None:
        """Create tables (safe to run again) and add a welcome post if empty."""
        init_schema()
        if posts.count_posts() == 0:
            posts.create_post("Hello from RDS", WELCOME, slug="hello-from-rds")
            click.echo("Added welcome post.")
        click.echo("Database ready.")

    @app.cli.command("list-posts")
    def list_posts() -> None:
        for p in posts.list_posts():
            click.echo(f"{p['created_at']:%Y-%m-%d}  {p['slug']}  {p['title']}")

    @app.cli.command("create-post")
    @click.option("--title", required=True)
    @click.option("--slug", default=None, help="Defaults to a slug made from the title.")
    @click.option("--file", "body", type=click.File("r", encoding="utf-8"), required=True,
                  help="Markdown file, or - for stdin.")
    def create_post(title: str, slug: str | None, body) -> None:
        try:
            created = posts.create_post(title, body.read(), slug)
        except psycopg.errors.UniqueViolation:
            raise click.ClickException("A post with that slug already exists; pass --slug")
        click.echo(f"Created /posts/{created}")

    @app.cli.command("delete-post")
    @click.argument("slug")
    def delete_post(slug: str) -> None:
        if not posts.delete_post(slug):
            raise click.ClickException(f"No post with slug {slug!r}")
        click.echo(f"Deleted {slug}")
