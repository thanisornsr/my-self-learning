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
