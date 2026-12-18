from flask import Blueprint, abort, redirect, render_template

from . import media, posts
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


@bp.get("/media/<path:key>")
def media_file(key: str):
    if not media.bucket() or not media.is_valid_key(key):
        abort(404)
    resp = redirect(media.presigned_url(key), code=302)
    # Let browsers reuse the signed link for a while, but not past its expiry.
    resp.headers["Cache-Control"] = "private, max-age=600"
    return resp


@bp.get("/healthz")
def healthz():
    get_db().execute("SELECT 1")
    return {"status": "ok", "database": "ok"}
