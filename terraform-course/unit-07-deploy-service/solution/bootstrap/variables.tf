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
