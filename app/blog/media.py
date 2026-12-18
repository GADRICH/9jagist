"""Post images in a private S3 bucket.

Posts link to /media/images/<name>. The app answers with a redirect to a
presigned S3 URL: a link signed with the server's IAM role credentials that
works for a short time, so the bucket itself never has to be public.
"""

import mimetypes
import re
import uuid
from pathlib import Path

from flask import current_app

PREFIX = "images/"
URL_TTL_SECONDS = 3600
SAFE_NAME = re.compile(r"[^a-z0-9._-]+")


def _client():
    import boto3
    from botocore.config import Config

    region = current_app.config["AWS_REGION"]
    return boto3.client(
        "s3",
        region_name=region,
        # Regional endpoint + SigV4: presigned URLs work in every region.
        endpoint_url=f"https://s3.{region}.amazonaws.com" if region else None,
        config=Config(signature_version="s3v4", s3={"addressing_style": "virtual"}),
    )


def bucket() -> str | None:
    return current_app.config.get("MEDIA_BUCKET")


def is_valid_key(key: str) -> bool:
    return key.startswith(PREFIX) and ".." not in key and len(key) <= 512


def presigned_url(key: str) -> str:
    return _client().generate_presigned_url(
        "get_object",
        Params={"Bucket": bucket(), "Key": key},
        ExpiresIn=URL_TTL_SECONDS,
    )


def upload(path: Path) -> str:
    """Upload a local file under images/ and return its key."""
    stem = SAFE_NAME.sub("-", path.stem.lower()).strip("-") or "image"
    key = f"{PREFIX}{stem}-{uuid.uuid4().hex[:8]}{path.suffix.lower()}"
    content_type = mimetypes.guess_type(path.name)[0] or "application/octet-stream"
    _client().upload_file(str(path), bucket(), key, ExtraArgs={"ContentType": content_type})
    return key


def list_keys() -> list[str]:
    paginator = _client().get_paginator("list_objects_v2")
    keys: list[str] = []
    for page in paginator.paginate(Bucket=bucket(), Prefix=PREFIX):
        keys += [obj["Key"] for obj in page.get("Contents", [])]
    return keys
