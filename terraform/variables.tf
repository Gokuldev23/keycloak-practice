# variables.tf
# Variables are the inputs to your config — like function parameters. They let
# you avoid hardcoding values and reuse the same files across environments
# (dev/staging/prod) by passing different values.
variable "kc_url" {
  type    = string
  default = "http://localhost:8080"
}

variable "kc_admin_user" {
  type    = string
  default = "admin"
}

variable "kc_admin_password" {
  type      = string
  default   = "admin"
  sensitive = true # tells Terraform to mask this in plan/apply output
}

variable "user_password" {
  type        = string
  default     = "password"
  sensitive   = true
  description = "Password set for alice/bob/carol"
}
