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
  value = aws_vpc.main.id
}

output "public_subnet_ids" {
  description = "Subnet IDs keyed by availability zone."
  value       = { for az, s in aws_subnet.public : az => s.id }
}

output "service_url" {
  description = "Open this in a browser or curl it."
  value       = "http://${aws_lb.main.dns_name}"
}

output "ecs_cluster" {
  value = aws_ecs_cluster.main.name
}

output "ecs_service" {
  value = aws_ecs_service.app.name
}
