# Phase 3: the database.
#
# PostgreSQL on RDS in the private subnets. It has no public IP, and its
# security group only accepts connections from the web server's security group.
# Connection details live in SSM Parameter Store; the password is a SecureString.

# --- Security group ---------------------------------------------------------

resource "aws_security_group" "db" {
  name        = "${var.project}-db"
  description = "Blog database: Postgres from the web server only"
  vpc_id      = aws_vpc.main.id

  tags = { Name = "${var.project}-db" }
}

# Source is a security group, not an IP range: any instance in sg-web may
# connect, and nothing else can, even from inside the VPC.
resource "aws_vpc_security_group_ingress_rule" "db_from_web" {
  security_group_id            = aws_security_group.db.id
  description                  = "Postgres from the web server"
  referenced_security_group_id = aws_security_group.web.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}

# --- Subnet group (must span at least two AZs) ------------------------------

resource "aws_db_subnet_group" "main" {
  name        = "db-${var.project}"
  description = "Private subnets for the blog database"
  subnet_ids  = aws_subnet.private[*].id
}

# --- Credentials ------------------------------------------------------------

resource "random_password" "db" {
  length = 32
  # RDS rejects / @ " and spaces in master passwords.
  override_special = "!#$%^&*()-_=+[]{}<>:?"
}

# --- The database instance --------------------------------------------------

resource "aws_db_instance" "main" {
  # RDS identifiers must start with a letter, and the project name starts with a digit.
  identifier     = "db-${var.project}"
  engine         = "postgres"
  engine_version = var.db_engine_version
  instance_class = var.db_instance_class

  db_name  = "blog"
  username = "blogadmin"
  password = random_password.db.result
  port     = 5432

  allocated_storage = 20
  storage_type      = "gp3"
  storage_encrypted = true

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.db.id]
  publicly_accessible    = false
  multi_az               = false # one AZ keeps cost down; Multi-AZ doubles it

  backup_retention_period    = 1
  auto_minor_version_upgrade = true

  # Learning project: allow `terraform destroy` without a final snapshot.
  # For anything real, set deletion_protection = true and keep a final snapshot.
  deletion_protection = false
  skip_final_snapshot = true

  apply_immediately = true

  tags = { Name = "${var.project}-db" }
}

# --- Connection details in Parameter Store ----------------------------------

locals {
  param_prefix = "/${var.project}"
}

resource "aws_ssm_parameter" "db_host" {
  name  = "${local.param_prefix}/db/host"
  type  = "String"
  value = aws_db_instance.main.address
}

resource "aws_ssm_parameter" "db_name" {
  name  = "${local.param_prefix}/db/name"
  type  = "String"
  value = aws_db_instance.main.db_name
}

resource "aws_ssm_parameter" "db_user" {
  name  = "${local.param_prefix}/db/user"
  type  = "String"
  value = aws_db_instance.main.username
}

resource "aws_ssm_parameter" "db_password" {
  name  = "${local.param_prefix}/db/password"
  type  = "SecureString" # encrypted with the AWS-managed aws/ssm KMS key
  value = random_password.db.result
}

# --- Let the web server read (only) these parameters ------------------------

data "aws_caller_identity" "current" {}

data "aws_iam_policy_document" "web_read_params" {
  statement {
    sid       = "ReadBlogParameters"
    actions   = ["ssm:GetParameter", "ssm:GetParameters"]
    resources = ["arn:aws:ssm:${var.region}:${data.aws_caller_identity.current.account_id}:parameter${local.param_prefix}/*"]
  }
}

resource "aws_iam_role_policy" "web_read_params" {
  name   = "read-blog-parameters"
  role   = aws_iam_role.web.id
  policy = data.aws_iam_policy_document.web_read_params.json
}
