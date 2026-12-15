variable "region" {
  description = "AWS region for every resource in this environment."
  type        = string
  default     = "ap-southeast-1"
}

variable "project" {
  description = "Short name used as a prefix for resource names."
  type        = string
  default     = "slo-service"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,20}$", var.project))
    error_message = "project must be 3-21 characters: lowercase letters, digits and hyphens, starting with a letter."
  }
}

variable "environment" {
  description = "Environment name: dev or prod."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be \"dev\" or \"prod\"."
  }
}

variable "vpc_cidr" {
  description = "IPv4 range for the VPC."
  type        = string
  default     = "10.20.0.0/16"

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0)) && tonumber(split("/", var.vpc_cidr)[1]) <= 20
    error_message = "vpc_cidr must be a valid IPv4 CIDR block of /20 or larger."
  }
}

variable "az_count" {
  description = "How many availability zones to spread subnets across."
  type        = number
  default     = 2

  validation {
    condition     = var.az_count >= 2 && var.az_count <= 3
    error_message = "az_count must be 2 or 3. An application load balancer needs at least two zones."
  }
}

variable "images_to_keep" {
  description = "How many images the registry keeps before expiring the oldest."
  type        = number
  default     = 10
}

variable "container_port" {
  description = "Port the service listens on inside the container."
  type        = number
  default     = 8080
}

variable "image_tag" {
  description = "Tag of the image in ECR to run. `make up` sets it to the current git commit."
  type        = string
}

variable "desired_count" {
  description = "How many copies of the task to run."
  type        = number
  default     = 1
}

variable "task_cpu" {
  description = "Task CPU in units (1024 = one vCPU). 256 is the smallest Fargate size."
  type        = number
  default     = 256
}

variable "task_memory" {
  description = "Task memory in MiB. 512 is the smallest size allowed with 256 CPU units."
  type        = number
  default     = 512
}

variable "fail_rate" {
  description = "Fraction of requests the service fails on purpose (game days only)."
  type        = number
  default     = 0

  validation {
    condition     = var.fail_rate >= 0 && var.fail_rate <= 1
    error_message = "fail_rate must be between 0 and 1."
  }
}

variable "extra_latency_ms" {
  description = "Delay added to every request, in milliseconds (game days only)."
  type        = number
  default     = 0
}
