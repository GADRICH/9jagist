"""Command-line tools, run on the server through Session Manager:

    blog-cli init-db
    blog-cli list-posts
    blog-cli create-post --title "My post" --file post.md
    cat post.md | blog-cli create-post --title "My post" --file -
    blog-cli delete-post my-post
    blog-cli upload-image /tmp/photo.jpg
    blog-cli list-images
"""

from pathlib import Path

import click
import psycopg
from flask import Flask

from . import media, posts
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

    @app.cli.command("upload-image")
    @click.argument("path", type=click.Path(exists=True, dir_okay=False, path_type=Path))
    def upload_image(path: Path) -> None:
        """Upload an image to S3 and print the Markdown to use in a post."""
        _require_bucket()
        key = media.upload(path)
        click.echo(f"![{path.stem}](/media/{key})")

    @app.cli.command("list-images")
    def list_images() -> None:
        _require_bucket()
        for key in media.list_keys():
            click.echo(f"/media/{key}")


def _require_bucket() -> None:
    if not media.bucket():
        raise click.ClickException("No media bucket configured (apply Phase 4 Terraform first)")
