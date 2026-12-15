provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project     = "slo-service"
      Environment = local.environment
      ManagedBy   = "terraform"
    }
  }
}
