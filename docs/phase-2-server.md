# Phase 2: Launch the web server

Goal: one small EC2 instance in a public subnet that serves a test page, with
no SSH port and no key pair. You get a shell through Session Manager instead.

```
Internet ──80/443──▶ [sg: 9jagist-web] EC2 t4g.micro (public subnet, AZ a)
                                        └─ IAM role 9jagist-web
                                           └─ AmazonSSMManagedInstanceCore
```

## What it creates (8 resources)

| Resource | Why |
| --- | --- |
| `aws_security_group.web` + 3 rules | Allows 80 and 443 in from anywhere, all traffic out. Port 22 stays closed |
| `aws_iam_role.web` + policy attachment + instance profile | The instance's identity. `AmazonSSMManagedInstanceCore` lets Session Manager reach it |
| `aws_instance.web` | Amazon Linux 2023 on Graviton (arm64), IMDSv2 required, encrypted gp3 disk, nginx installed at first boot by `user_data.sh` |

## 1. Apply

In PowerShell, from the repo root:

```powershell
aws sso login --profile richie-admin
$env:AWS_PROFILE = "richie-admin"
git pull
cd infra\main
terraform init "-backend-config=backend.hcl"
terraform plan     # expect 8 to add, 0 to change, 0 to destroy
terraform apply
terraform output web_url
```

Wait about 2 minutes for first boot, then open the `web_url` in a browser. You
should see "9jagist is alive" with the instance ID and Availability Zone.

If the plan says `t4g.micro` is not offered in your AZ, set
`instance_type = "t3.micro"` in a `terraform.tfvars` file in `infra\main`.

## 2. Get a shell without SSH

**Option A, console (no install):** EC2 → Instances → `9jagist-web` →
**Connect** → **Session Manager** → **Connect**.

**Option B, PowerShell:** install the
[Session Manager plugin for Windows](https://docs.aws.amazon.com/systems-manager/latest/userguide/install-plugin-windows.html),
open a new PowerShell window, then:

```powershell
$env:AWS_PROFILE = "richie-admin"
aws ssm start-session --target (terraform output -raw web_instance_id)
```

Inside the session, try:

```sh
sudo systemctl status nginx
curl -s localhost | head -5
sudo cat /var/log/cloud-init-output.log | tail -20   # what user_data did
```

If the instance does not appear in Session Manager, wait 5 minutes: the SSM
agent registers after boot.

## 3. Check the security group

- `Test-NetConnection (terraform output -raw web_public_ip) -Port 80` → succeeds
- `Test-NetConnection (terraform output -raw web_public_ip) -Port 22` → fails, as
  it should

## Key ideas

| Concept | In this stack |
| --- | --- |
| Security group | A stateful firewall on the instance: replies to allowed traffic go out automatically |
| Instance role | The server gets short-lived AWS credentials from its role. No access keys on disk |
| Session Manager | Shell access through IAM and the SSM agent, logged in AWS, with no open port |
| IMDSv2 | The metadata service requires a session token, blocking a common SSRF attack |
| User data | A script that runs once on first boot. Changing it replaces the instance |

## Cost

About $6/month for t4g.micro plus about $3.65/month for its public IPv4
address, while running. New-account free plan credits cover this. To pause,
stop the instance in the console (a stopped instance releases its public IP,
so you pay only for its small disk, under $1/month), or run `terraform destroy`
when you are done for a while.

The public IP changes if you stop and start the instance. A fixed address and
HTTPS come in Phase 5 with your domain.

## Blog post idea

"A server with no SSH keys": security groups, instance roles, Session Manager,
and what IMDSv2 protects against.
