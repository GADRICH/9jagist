from flask import Blueprint, abort, render_template

from . import posts
from .db import get_db

bp = Blueprint("blog", __name__)


@bp.get("/")
def index():
    return render_template("index.html", posts=posts.list_posts())


@bp.get("/posts/<slug>")
def show(slug: str):
    post = posts.get_post(slug)
    if post is None:
        abort(404)
    return render_template("post.html", post=post, body=posts.render(post["body_md"]))


@bp.get("/healthz")
def healthz():
    get_db().execute("SELECT 1")
    return {"status": "ok", "database": "ok"}
