variable "project" {
  description = "Short name used to prefix and tag resources."
  type        = string
  default     = "9jagist"
}

variable "region" {
  description = "AWS region for every stack in this project."
  type        = string
  default     = "eu-north-1"
}

variable "alert_email" {
  description = "Email address that receives budget alerts."
  type        = string
}

variable "monthly_budget_usd" {
  description = "Monthly spend that triggers alerts, in US dollars."
  type        = number
  default     = 10
}
