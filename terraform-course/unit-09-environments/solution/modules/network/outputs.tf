output "vpc_id" {
  value = aws_vpc.main.id
}

output "public_subnet_ids" {
  description = "Public subnet IDs, in zone order."
  value       = [for az in local.azs : aws_subnet.public[az].id]
}

output "azs" {
  description = "The zones the subnets are in."
  value       = local.azs
}

output "public_subnet_cidrs" {
  description = "Zone to CIDR map, for checking the plan."
  value       = local.public_subnets
}
