# Phase 4: Images in a private S3 bucket

Goal: put pictures in posts without making anything public. Images live in a
private S3 bucket. When a visitor's browser asks for `/media/images/<name>`,
the app replies with a redirect to a **presigned URL**: a link signed with the
server's IAM role credentials that stops working after an hour.

```
Browser ──GET /media/images/vpc.png──▶ Flask (EC2)
        ◀── 302 to https://9jagist-media-<acct>.s3.eu-north-1.amazonaws.com/images/vpc.png?X-Amz-Signature=…
Browser ──GET signed URL──▶ S3 (private bucket, checks the signature)
```

## What it creates (8 resources)

| Resource | Why |
| --- | --- |
| `aws_s3_bucket.media` | `9jagist-media-<account-id>` (bucket names are global) |
| Public access block + ownership controls | No public ACLs or policies can ever be added; ACLs are off |
| Encryption + TLS-only bucket policy | Encrypted at rest; plain-HTTP requests are denied |
| Lifecycle rule | Cleans up half-finished uploads after a day |
| `aws_ssm_parameter.media_bucket` | `/9jagist/media/bucket` tells the app which bucket to use |
| `aws_iam_role_policy.web_media` | The web role may read, write and delete `images/*` only, and list only that prefix |

The server is **not** replaced: the app update is deployed with `blog-deploy`.

## 1. Apply the infrastructure

To test the pull request before merging, use its branch:

```powershell
aws sso login --profile richie-admin
$env:AWS_PROFILE = "richie-admin"
git fetch
git checkout phase-4-s3-images
cd infra\main
terraform plan     # expect 8 to add, 0 to change, 0 to destroy
terraform apply
terraform output media_bucket
```

## 2. Deploy the app update

In a Session Manager shell (EC2 → `9jagist-web` → **Connect** → **Session Manager**):

```sh
sudo blog-deploy phase-4-s3-images   # after merging, use: sudo blog-deploy main
```

## 3. Add an image to a post

**From your laptop (PowerShell)**: copy the image straight to S3 with your admin login:

```powershell
$bucket = terraform output -raw media_bucket
aws s3 cp C:\path\to\vpc-diagram.png "s3://$bucket/images/vpc-diagram.png"
aws s3 ls "s3://$bucket/images/"
```

Then use it in a post's Markdown:

```markdown
![My VPC](/media/images/vpc-diagram.png)
```

**Or from the server**: `blog-cli upload-image /tmp/photo.jpg` uploads a file
and prints the Markdown line to paste. `blog-cli list-images` lists them all.

**Or in the console**: S3 → the bucket → **Create folder** `images` → open it →
**Upload**. The link is `/media/images/<file name>`, case-sensitive.

If `aws s3 cp` fails with `AWS_IO_DNS_INVALID_NAME`, the CLI's fast upload
engine can't resolve the bucket's hostname. Run `ipconfig /flushdns`, check that
Windows DNS is set to 8.8.8.8 / 1.1.1.1 (see Phase 0 troubleshooting), or switch
the CLI to its classic engine:
`aws configure set s3.preferred_transfer_client classic --profile richie-admin`.
If `aws s3 cp` says the SSO token expired, run `aws sso login --profile richie-admin`.

## 4. Check your work

- S3 → `9jagist-media-…` → **Permissions**: *Block all public access: On*.
- Open an image's S3 object URL directly (without the signature): **Access Denied**.
- Open `/media/images/<name>` on your blog: the image loads. In the browser's
  network tab, note the 302 and the `X-Amz-Expires=3600` in the signed URL.

## Key ideas

| Concept | In this stack |
| --- | --- |
| Block Public Access | Account-proof guardrail: even a mistaken policy cannot make objects public |
| Presigned URL | Temporary, signed permission to `GET` one object, made by someone who has access |
| Prefix-scoped IAM | `arn:…:bucket/images/*` and an `s3:prefix` condition limit the role to one folder |
| Bucket policy vs IAM policy | The bucket policy denies non-TLS for everyone; IAM grants the web role access |

A CDN (CloudFront) in front of the bucket would cache images closer to readers.
It is left out to keep the project small; it is a good "what I'd add next" item.

## Cost

A few cents a month: S3 Standard storage is about $0.023 per GB-month, plus
tiny request charges.

## Blog post idea

"S3 without public buckets": Block Public Access, presigned URLs, and scoping
an IAM role to a single prefix.
