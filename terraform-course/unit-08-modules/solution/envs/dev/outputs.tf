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

output "vpc_id" {
  value = module.network.vpc_id
}

output "service_url" {
  description = "Open this in a browser or curl it."
  value       = module.service.url
}

output "ecs_cluster" {
  value = module.service.cluster_name
}

output "ecs_service" {
  value = module.service.service_name
}
