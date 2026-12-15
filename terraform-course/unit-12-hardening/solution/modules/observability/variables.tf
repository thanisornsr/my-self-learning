variable "name" {
  description = "Prefix for alarm, topic and dashboard names, for example slo-service-dev."
  type        = string
}

variable "alb_arn_suffix" {
  description = "The load balancer's arn_suffix (app/<name>/<id>): its CloudWatch dimension."
  type        = string
}

variable "target_group_arn_suffix" {
  description = "The target group's arn_suffix: its CloudWatch dimension."
  type        = string
}

variable "cluster_name" {
  type = string
}

variable "service_name" {
  type = string
}

variable "log_group_name" {
  type = string
}

variable "alert_email" {
  description = "Email address for alerts. null or \"\" means alarms fire but notify nobody."
  type        = string
  default     = null
  # Hidden in plans: CI plan output is public in a public repo.
  sensitive = true
}

variable "slo_target" {
  description = "Availability SLO: the fraction of requests that must succeed over 30 days."
  type        = number
  default     = 0.995

  validation {
    condition     = var.slo_target > 0.9 && var.slo_target < 1
    error_message = "slo_target must be between 0.9 and 1 (exclusive). 1 would leave no error budget."
  }
}

variable "min_requests" {
  description = "Below this many requests in a window, the error ratio counts as 0. Stops one failed request out of three from paging."
  type        = number
  default     = 20
}

variable "latency_p99_seconds" {
  description = "Alert when p99 response time stays above this for 15 minutes."
  type        = number
  default     = 0.5
}
