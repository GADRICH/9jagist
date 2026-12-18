# Phase 4: images.
#
# A private S3 bucket for post images. Nothing in it is public: the app hands
# visitors a presigned URL (a link signed with the server's role credentials
# that expires after an hour). The web server's role may only touch images/*.

resource "aws_s3_bucket" "media" {
  # Bucket names are global, so the account ID keeps this one unique.
  bucket = "${var.project}-media-${data.aws_caller_identity.current.account_id}"

  # Learning project: lets `terraform destroy` remove the bucket with its images.
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "media" {
  bucket = aws_s3_bucket.media.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "media" {
  bucket = aws_s3_bucket.media.id

  rule {
    object_ownership = "BucketOwnerEnforced" # ACLs off; access is IAM-only
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "media" {
  bucket = aws_s3_bucket.media.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "media" {
  bucket = aws_s3_bucket.media.id

  rule {
    id     = "abort-incomplete-uploads"
    status = "Enabled"
    filter {}

    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }
}

# Deny any request that is not sent over HTTPS.
resource "aws_s3_bucket_policy" "media_tls_only" {
  bucket = aws_s3_bucket.media.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "DenyInsecureTransport"
      Effect    = "Deny"
      Principal = "*"
      Action    = "s3:*"
      Resource  = [aws_s3_bucket.media.arn, "${aws_s3_bucket.media.arn}/*"]
      Condition = { Bool = { "aws:SecureTransport" = "false" } }
    }]
  })

  depends_on = [aws_s3_bucket_public_access_block.media]
}

# --- Tell the app which bucket to use -----------------------------------------

resource "aws_ssm_parameter" "media_bucket" {
  name  = "${local.param_prefix}/media/bucket"
  type  = "String"
  value = aws_s3_bucket.media.bucket
}

# --- Least-privilege access for the web server --------------------------------

data "aws_iam_policy_document" "web_media" {
  statement {
    sid       = "ReadWriteImages"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.media.arn}/images/*"]
  }

  statement {
    sid       = "ListImages"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.media.arn]

    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["images/*"]
    }
  }
}

resource "aws_iam_role_policy" "web_media" {
  name   = "blog-media-images"
  role   = aws_iam_role.web.id
  policy = data.aws_iam_policy_document.web_media.json
}
