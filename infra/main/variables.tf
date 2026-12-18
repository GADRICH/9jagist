variable "project" {
  description = "Short name used to prefix and tag resources."
  type        = string
  default     = "9jagist"
}

variable "region" {
  description = "AWS region. Must match the bootstrap stack."
  type        = string
  default     = "eu-north-1"
}

variable "vpc_cidr" {
  description = "Address range for the whole VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "One public subnet per Availability Zone (web server lives here)."
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "private_subnet_cidrs" {
  description = "One private subnet per Availability Zone (database lives here). RDS needs at least two AZs."
  type        = list(string)
  default     = ["10.0.11.0/24", "10.0.12.0/24"]
}

variable "instance_type" {
  description = "EC2 size for the web server. Graviton (t4g) is cheapest; t3.micro also works."
  type        = string
  default     = "t4g.micro"
}

variable "db_instance_class" {
  description = "RDS size. db.t4g.micro is the smallest Graviton class."
  type        = string
  default     = "db.t4g.micro"
}

variable "db_engine_version" {
  description = "PostgreSQL major version. RDS picks the latest minor version."
  type        = string
  default     = "17"
}

variable "app_repo_url" {
  description = "Public Git repository the web server clones the app from."
  type        = string
  default     = "https://github.com/GADRICH/9jagist.git"
}

variable "app_git_ref" {
  description = "Branch or tag of the app to deploy. Use a PR branch to test before merging."
  type        = string
  default     = "main"
}
