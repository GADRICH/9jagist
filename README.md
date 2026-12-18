# 9jagist

A small blog on AWS, built one piece at a time to learn the core infrastructure:
IAM, VPC, security groups, EC2, RDS, S3 and CloudWatch. Every piece is written in
Terraform, and each phase gets its own blog post.

## Architecture (target)

```
Visitor ──HTTPS──▶ EC2 (Flask app, public subnet)
                     │  security group: 80/443 in, no SSH (Session Manager)
                     │  IAM role: one S3 bucket + CloudWatch logs
                     ├──5432──▶ RDS Postgres (private subnets, no public IP)
                     ├────────▶ S3 bucket (post images, private)
                     └────────▶ CloudWatch (logs, CPU + billing alarms)
```

## Phases

| Phase | What it builds | Status |
| --- | --- | --- |
| 0. Account safety | Root MFA, admin login, $10 budget alert, Terraform state bucket | Done ([guide](docs/phase-0-account-safety.md)) |
| 1. Network | VPC, 2 public + 2 private subnets, internet gateway, route tables | Done ([guide](docs/phase-1-network.md)) |
| 2. Server | EC2, web security group, instance role, Session Manager | In review ([guide](docs/phase-2-server.md)) |
| 3. Database | RDS Postgres, DB security group, password in Parameter Store | Not started |
| 4. Storage | Private S3 bucket, least-privilege policy, presigned URLs | Not started |
| 5. Ops and polish | CloudWatch, HTTPS, GitHub Actions deploys, teardown | Not started |

## Repository layout

```
infra/
  bootstrap/   Phase 0: budget alert + S3 bucket for Terraform state (local state)
  main/        Phase 1+: the blog's infrastructure (state stored in S3)
docs/          Step-by-step guide for each phase
```

## Cost

Roughly $25 a month once every phase is running, mostly RDS and EC2. Phase 0 and
Phase 1 cost close to nothing: a VPC, subnets, route tables and an internet
gateway are free, and the state bucket holds a few kilobytes.

## Requirements

- Terraform 1.10 or newer
- AWS CLI v2, signed in as an admin user (not root) through IAM Identity Center
- Region: eu-north-1 (Stockholm). Change `region` in the tfvars and `backend.hcl` to use another
