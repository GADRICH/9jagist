# Phase 1: Build the network

Goal: a VPC with public subnets (for the web server) and private subnets (for
the database) in two Availability Zones.

```
VPC 10.0.0.0/16
├── public  10.0.1.0/24  (AZ a) ─┐
├── public  10.0.2.0/24  (AZ b) ─┴─ 0.0.0.0/0 → internet gateway
├── private 10.0.11.0/24 (AZ a) ─┐
└── private 10.0.12.0/24 (AZ b) ─┴─ local routes only
```

## 1. Build it by hand first (optional, recommended)

In the console, **VPC → Create VPC → VPC only**, then create the subnets,
internet gateway and route tables yourself. Look at how a subnet becomes
"public" only because its route table points at an internet gateway. Then
delete everything you made by hand before running Terraform.

## 2. Build it with Terraform

```powershell
cd infra\main
@"
bucket = "9jagist-tfstate-<account-id>"
region = "eu-north-1"
"@ | Set-Content backend.hcl -Encoding ascii   # use the state_bucket output from Phase 0
terraform init "-backend-config=backend.hcl"   # quotes needed in PowerShell
terraform plan    # expect 12 resources to add
terraform apply
terraform output
```

Commit the generated `.terraform.lock.hcl` file after your first `init`.

## 3. Check your work

- Console → VPC → **Resource map**: you should see 4 subnets, 2 route tables
  and 1 internet gateway.
- The private route table has only the `local` route.
- `terraform output` lists the VPC and subnet IDs. Phase 2 and 3 use them.

## Key ideas

| Concept | In this stack |
| --- | --- |
| CIDR | `/16` gives the VPC 65,536 addresses; each `/24` subnet gets 256 (AWS reserves 5) |
| Public subnet | Has a route to the internet gateway; instances get a public IP |
| Private subnet | No internet route; only reachable from inside the VPC |
| Two AZs | RDS requires a subnet group spanning at least two AZs |
| No NAT gateway | Saves about $32/month; nothing private needs outbound internet |

## Cost

Free. VPCs, subnets, route tables and internet gateways have no hourly charge.

## Blog post idea

"Drawing my own network in AWS": what makes a subnet public, why the database
gets its own subnets, and what a NAT gateway would cost.
