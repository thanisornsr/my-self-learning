variable "name" {
  description = "Prefix for resource names, for example slo-service-dev."
  type        = string
}

variable "vpc_cidr" {
  description = "IPv4 range for the VPC. Must be /20 or larger."
  type        = string

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0)) && tonumber(split("/", var.vpc_cidr)[1]) <= 20
    error_message = "vpc_cidr must be a valid IPv4 CIDR block of /20 or larger."
  }
}

variable "az_count" {
  description = "How many availability zones to spread subnets across (2 or 3)."
  type        = number
  default     = 2

  validation {
    condition     = var.az_count >= 2 && var.az_count <= 3
    error_message = "az_count must be 2 or 3. An application load balancer needs at least two zones."
  }
}
