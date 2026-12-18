"""Where the database connection settings come from.

On EC2 the app reads them from SSM Parameter Store, using the instance's IAM
role (no credentials in files or environment variables). For local development,
set DATABASE_URL instead.
"""

import os

from psycopg.conninfo import make_conninfo


def load_database_conninfo() -> str:
    url = os.environ.get("DATABASE_URL")
    if url:
        return url

    import boto3  # only needed on AWS

    prefix = os.environ.get("PARAM_PREFIX", "/9jagist")
    names = {key: f"{prefix}/db/{key}" for key in ("host", "name", "user", "password")}

    region = os.environ.get("AWS_REGION") or os.environ.get("AWS_DEFAULT_REGION")
    ssm = boto3.client("ssm", region_name=region)
    resp = ssm.get_parameters(Names=list(names.values()), WithDecryption=True)
    missing = resp.get("InvalidParameters", [])
    if missing:
        raise RuntimeError(f"Missing SSM parameters: {', '.join(missing)}")
    values = {p["Name"]: p["Value"] for p in resp["Parameters"]}

    return make_conninfo(
        host=values[names["host"]],
        dbname=values[names["name"]],
        user=values[names["user"]],
        password=values[names["password"]],
        port=5432,
        sslmode="require",  # RDS for PostgreSQL 15+ only accepts TLS connections
        connect_timeout=5,
    )
