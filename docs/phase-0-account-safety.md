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
5. On your computer:
   ```sh
   aws configure sso          # use the "AWS access portal URL" from Identity Center
   aws sts get-caller-identity --profile <profile-name>
   export AWS_PROFILE=<profile-name>
   ```

**What you learn:** users, permission sets (policies), and why short-lived
credentials beat long-lived access keys.

## 3. Run the bootstrap stack (Terraform)

```sh
cd infra/bootstrap
cp terraform.tfvars.example terraform.tfvars   # set alert_email
terraform init
terraform plan        # read it: 1 budget + 1 S3 bucket and its settings
terraform apply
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

## Blog post idea

"Locking down a brand-new AWS account": root vs admin, MFA, why the budget
alert is the first resource, and why Terraform state needs its own bucket.
