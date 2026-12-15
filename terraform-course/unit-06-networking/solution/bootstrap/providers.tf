provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = "slo-service"
      Component = "bootstrap"
      ManagedBy = "terraform"
    }
  }
}
