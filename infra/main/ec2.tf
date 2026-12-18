# Phase 2: the web server.
#
# One small EC2 instance in a public subnet. It accepts HTTP/HTTPS from the
# internet, has NO SSH port and NO key pair: you get a shell through AWS
# Systems Manager Session Manager, which works over the instance's IAM role.

# --- Security group ---------------------------------------------------------

resource "aws_security_group" "web" {
  name        = "${var.project}-web"
  description = "Blog web server: HTTP and HTTPS from anywhere, no SSH"
  vpc_id      = aws_vpc.main.id

  tags = { Name = "${var.project}-web" }
}

resource "aws_vpc_security_group_ingress_rule" "web_http" {
  security_group_id = aws_security_group.web.id
  description       = "HTTP from anywhere"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_ingress_rule" "web_https" {
  security_group_id = aws_security_group.web.id
  description       = "HTTPS from anywhere"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

# Outbound: allow all (package installs, Session Manager, S3, RDS later).
resource "aws_vpc_security_group_egress_rule" "web_all_out" {
  security_group_id = aws_security_group.web.id
  description       = "All outbound"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# --- IAM role the instance runs as -----------------------------------------

data "aws_iam_policy_document" "ec2_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "web" {
  name               = "${var.project}-web"
  description        = "Role for the blog web server"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json
}

# Lets Session Manager open a shell on the instance (replaces SSH).
resource "aws_iam_role_policy_attachment" "web_ssm" {
  role       = aws_iam_role.web.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "web" {
  name = "${var.project}-web"
  role = aws_iam_role.web.name
}

# --- The instance -----------------------------------------------------------

locals {
  # Graviton families have a "g" after the generation number (t4g, m7g...).
  web_arch = can(regex("^[a-z]+[0-9]+g", var.instance_type)) ? "arm64" : "x86_64"
}

# Latest Amazon Linux 2023 image, published by AWS in Parameter Store.
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-${local.web_arch}"
}

resource "aws_instance" "web" {
  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public[0].id
  vpc_security_group_ids = [aws_security_group.web.id]
  iam_instance_profile   = aws_iam_instance_profile.web.name

  user_data                   = file("${path.module}/user_data.sh")
  user_data_replace_on_change = true

  # Require IMDSv2 (session tokens) for the instance metadata service.
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  root_block_device {
    volume_type = "gp3"
    encrypted   = true
  }

  # A new AMI is published every few weeks; don't replace the server each time.
  lifecycle {
    ignore_changes = [ami]
  }

  tags = { Name = "${var.project}-web" }
}
