"""9jagist: a small Flask blog backed by PostgreSQL on RDS."""

from flask import Flask

from . import cli, db, views
from .config import load_database_conninfo


def create_app() -> Flask:
    app = Flask(__name__)
    app.config["DB_CONNINFO"] = load_database_conninfo()

    db.init_app(app)
    cli.init_app(app)
    app.register_blueprint(views.bp)
    return app
