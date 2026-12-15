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

output "dashboard_url" {
  value = module.observability.dashboard_url
}
