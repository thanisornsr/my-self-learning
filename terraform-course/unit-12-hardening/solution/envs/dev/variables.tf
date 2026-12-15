# Only values that change from one apply to the next are variables. The rest
# are written in main.tf.

variable "region" {
  type    = string
  default = "ap-southeast-1"
}

variable "image_tag" {
  description = "Tag of the image in ECR to run. `make up` sets it to the current git commit."
  type        = string
}

variable "fail_rate" {
  description = "Fraction of requests the service fails on purpose (game days only)."
  type        = number
  default     = 0
}

variable "extra_latency_ms" {
  description = "Delay added to every request, in milliseconds (game days only)."
  type        = number
  default     = 0
}

variable "alert_email" {
  description = "Where alerts go. Set it in terraform.tfvars (git-ignored) or as TF_VAR_alert_email."
  type        = string
  default     = null
  # Hidden in plans: CI plan output is public in a public repo.
  sensitive = true
}
