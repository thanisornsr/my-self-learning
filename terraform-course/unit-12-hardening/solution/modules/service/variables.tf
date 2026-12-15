variable "name" {
  description = "Prefix for resource names, for example slo-service-dev. At most 32 characters (load balancer name limit)."
  type        = string

  validation {
    condition     = length(var.name) <= 32
    error_message = "name must be 32 characters or fewer, because load balancer and target group names are limited to 32."
  }
}

variable "environment" {
  description = "dev or prod. Passed to the container."
  type        = string
}

variable "vpc_id" {
  type = string
}

variable "subnet_ids" {
  description = "Public subnets for the load balancer and the tasks. At least two zones."
  type        = list(string)

  validation {
    condition     = length(var.subnet_ids) >= 2
    error_message = "An application load balancer needs subnets in at least two zones."
  }
}

variable "ecr_repository_arn" {
  description = "ARN of the image repository. The execution role may pull from this repository only."
  type        = string
}

variable "permissions_boundary_arn" {
  description = "Permissions boundary for the roles this module creates. The CI deploy roles may only create roles that have it."
  type        = string
  default     = null
}

variable "admin_token_version" {
  description = "Increase by one to generate a new admin token (rotation). New tasks pick it up on the next deploy."
  type        = number
  default     = 1
}

variable "image" {
  description = "Full image reference: repository URL and tag."
  type        = string
}

variable "image_tag" {
  description = "The tag alone, reported by the service as its version."
  type        = string
}

variable "container_port" {
  type    = number
  default = 8080
}

variable "desired_count" {
  type    = number
  default = 1
}

variable "task_cpu" {
  description = "CPU units (1024 = one vCPU)."
  type        = number
  default     = 256
}

variable "task_memory" {
  description = "Memory in MiB. Must be a valid pair with task_cpu."
  type        = number
  default     = 512
}

variable "log_retention_days" {
  type    = number
  default = 7
}

variable "fail_rate" {
  description = "Fraction of requests failed on purpose (game days only)."
  type        = number
  default     = 0

  validation {
    condition     = var.fail_rate >= 0 && var.fail_rate <= 1
    error_message = "fail_rate must be between 0 and 1."
  }
}

variable "extra_latency_ms" {
  description = "Delay added to every request (game days only)."
  type        = number
  default     = 0
}
