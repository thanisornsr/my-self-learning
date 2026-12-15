variable "region" {
  description = "Region for the state bucket. Keep it the same as the environments."
  type        = string
  default     = "ap-southeast-1"
}

variable "budget_email" {
  description = "Where budget alerts go. Set it in terraform.tfvars, which git ignores."
  type        = string
}

variable "monthly_budget_usd" {
  description = "Monthly cost budget in US dollars."
  type        = number
  default     = 10
}

variable "github_repository" {
  description = "The GitHub repository allowed to deploy, as owner/name."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9-]+/[A-Za-z0-9._-]+$", var.github_repository))
    error_message = "github_repository must look like owner/name."
  }
}
