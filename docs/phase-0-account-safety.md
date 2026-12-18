# Phase 0: Lock down the AWS account

Goal: never use the root user again, get an email before spending more than
$10, and give Terraform a safe place to store its state.

## 1. Protect the root user (console, 5 minutes)

1. Sign in as root at https://console.aws.amazon.com.
2. Top-right menu → **Security credentials** → **Assign MFA device**. Use an
   authenticator app or a passkey.
3. On the same page, make sure there are **no access keys** for root. Delete
   any that exist.

**What you learn:** the root user can do anything, including closing the
account, and IAM policies cannot restrict it. It should only be used for the
few tasks that require it.

## 2. Create an admin login for daily work

Recommended: **IAM Identity Center** (single sign-on, short-lived credentials).

1. Console → **IAM Identity Center** → **Enable**.
2. **Users** → **Add user** (your name and email). Accept the invite email and
   set up MFA.
3. **Permission sets** → **Create** → predefined **AdministratorAccess**.
4. **AWS accounts** → select your account → **Assign users** → your user +
   AdministratorAccess.
5. On your computer, set up a CLI profile (this project uses `richie-admin`):
   ```powershell
   aws configure sso --profile richie-admin   # use the "AWS access portal URL" from Identity Center
   ```

Before any Terraform command, in each new PowerShell window:

```powershell
aws sso login --profile richie-admin
$env:AWS_PROFILE = "richie-admin"
aws sts get-caller-identity       # should show your account ID and the AdministratorAccess role
```

Terraform reads `AWS_PROFILE`, so the code itself has no profile name in it.
On macOS or Linux, use `export AWS_PROFILE=richie-admin` instead.

**What you learn:** users, permission sets (policies), and why short-lived
credentials beat long-lived access keys.

## 3. Run the bootstrap stack (Terraform)

```powershell
cd infra\bootstrap
Copy-Item terraform.tfvars.example terraform.tfvars
notepad terraform.tfvars    # set alert_email, then save
terraform init
terraform plan              # read it: 1 budget + 1 S3 bucket and its settings
terraform apply             # type "yes" when asked
terraform output state_bucket
```

Then confirm the subscription email AWS Budgets sends you (check spam).

Keep the `terraform.tfstate` file in `infra/bootstrap/` safe. It is git-ignored
on purpose. If you lose it, the resources keep working; you would just need to
`terraform import` them to manage them again.

**What it creates:**

| Resource | Why |
| --- | --- |
| `aws_budgets_budget` | Email at 80% of actual and 100% of forecast monthly spend |
| `aws_s3_bucket` + versioning, encryption, public access block, TLS-only policy | Remote state for `infra/main`, with history to roll back a bad apply |

The bucket has `prevent_destroy` so a stray `terraform destroy` cannot delete it.

## Troubleshooting

### `no such host` for `<account-id>.s3-control.<region>.amazonaws.com`

The AWS provider reads bucket tags through the S3 Control API, which has its own
hostname. If your network's DNS cannot resolve it, `apply` creates the bucket but
then fails, and Terraform marks the bucket as *tainted* (it would delete and
recreate it on the next apply).

1. Check DNS: `Resolve-DnsName <account-id>.s3-control.eu-north-1.amazonaws.com`.
   If it fails, point Windows at public DNS servers: **Settings → Network &
   internet → (your adapter) → DNS server assignment → Edit → Manual → IPv4**,
   preferred `8.8.8.8`, alternate `1.1.1.1`. Then run `ipconfig /flushdns` and
   check again. This error can come back on later applies until DNS is fixed.
2. Keep the bucket instead of recreating it:
   ```powershell
   terraform untaint aws_s3_bucket.tfstate
   ```
3. If a resource exists in AWS but is missing from state ("already exists"
   errors), import it, then plan again:
   ```powershell
   terraform import aws_budgets_budget.monthly <account-id>:9jagist-monthly
   terraform import aws_s3_bucket.tfstate 9jagist-tfstate-<account-id>
   terraform plan    # should show nothing to destroy
   terraform apply
   ```

## Blog post idea

"Locking down a brand-new AWS account": root vs admin, MFA, why the budget
alert is the first resource, and why Terraform state needs its own bucket.
