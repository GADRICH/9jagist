"""Where the app's settings come from.

On EC2 the app reads them from SSM Parameter Store, using the instance's IAM
role (no credentials in files or environment variables). For local development,
set DATABASE_URL (and optionally MEDIA_BUCKET) instead.
"""

import os
from dataclasses import dataclass

from psycopg.conninfo import make_conninfo


@dataclass
class Settings:
    db_conninfo: str
    media_bucket: str | None
    region: str | None


def aws_region() -> str | None:
    return os.environ.get("AWS_REGION") or os.environ.get("AWS_DEFAULT_REGION")


def load_settings() -> Settings:
    url = os.environ.get("DATABASE_URL")
    if url:
        return Settings(url, os.environ.get("MEDIA_BUCKET"), aws_region())

    import boto3  # only needed on AWS

    prefix = os.environ.get("PARAM_PREFIX", "/9jagist")
    db = {key: f"{prefix}/db/{key}" for key in ("host", "name", "user", "password")}
    media_bucket = f"{prefix}/media/bucket"

    ssm = boto3.client("ssm", region_name=aws_region())
    resp = ssm.get_parameters(Names=[*db.values(), media_bucket], WithDecryption=True)
    values = {p["Name"]: p["Value"] for p in resp["Parameters"]}
    missing = [name for name in db.values() if name not in values]
    if missing:
        raise RuntimeError(f"Missing SSM parameters: {', '.join(missing)}")

    conninfo = make_conninfo(
        host=values[db["host"]],
        dbname=values[db["name"]],
        user=values[db["user"]],
        password=values[db["password"]],
        port=5432,
        sslmode="require",  # RDS for PostgreSQL 15+ only accepts TLS connections
        connect_timeout=5,
    )
    # The media bucket is optional, so the blog still runs before Phase 4 is applied.
    return Settings(conninfo, values.get(media_bucket), aws_region())
