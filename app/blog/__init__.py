"""9jagist: a small Flask blog backed by PostgreSQL on RDS and S3."""

from flask import Flask

from . import cli, db, views
from .config import load_settings


def create_app() -> Flask:
    app = Flask(__name__)
    settings = load_settings()
    app.config["DB_CONNINFO"] = settings.db_conninfo
    app.config["MEDIA_BUCKET"] = settings.media_bucket
    app.config["AWS_REGION"] = settings.region

    db.init_app(app)
    cli.init_app(app)
    app.register_blueprint(views.bp)
    return app
