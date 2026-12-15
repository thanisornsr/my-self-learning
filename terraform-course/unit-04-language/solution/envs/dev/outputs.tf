output "ecr_repository_url" {
  description = "Push the service image here."
  value       = aws_ecr_repository.app.repository_url
}

output "account_id" {
  description = "The AWS account Terraform is using. Marked sensitive so it stays out of CI logs."
  value       = data.aws_caller_identity.current.account_id
  sensitive   = true
}

output "region" {
  value = data.aws_region.current.region
}

output "public_subnet_plan" {
  description = "Zone to CIDR map that Unit 6 will turn into subnets."
  value       = local.public_subnets
}
