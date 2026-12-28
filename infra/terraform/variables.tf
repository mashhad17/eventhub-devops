variable "region" {
  type    = string
  default = "us-east-1"
}

variable "account_id" {
  type        = string
  description = "The AWS account this project may be created in"
}

variable "admin_cidr" {
  type        = string
  description = "Who can open SSH, Jenkins, SonarQube and the monitoring tools, e.g. 203.0.113.7/32"
  validation {
    condition     = can(cidrhost(var.admin_cidr, 0)) && var.admin_cidr != "0.0.0.0/0"
    error_message = "Use your own address, e.g. 203.0.113.7/32, not the whole internet."
  }
}

variable "public_key_path" {
  type    = string
  default = "../ansible/secrets/id_ed25519.pub"
}
