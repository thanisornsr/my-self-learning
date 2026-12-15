provider "aws" {
  region = "ap-southeast-1"

  # Added to every resource this provider creates, so the bill and the console
  # can be filtered by project.
  default_tags {
    tags = {
      Project     = "slo-service"
      Environment = "dev"
      ManagedBy   = "terraform"
    }
  }
}
