output "url" {
  value = "http://${aws_lb.main.dns_name}"
}

output "cluster_name" {
  value = aws_ecs_cluster.main.name
}

output "service_name" {
  value = aws_ecs_service.app.name
}

output "log_group_name" {
  value = aws_cloudwatch_log_group.app.name
}

# CloudWatch identifies a load balancer and target group in metric dimensions
# by these suffixes, not by full ARNs. The observability module needs them.
output "alb_arn_suffix" {
  value = aws_lb.main.arn_suffix
}

output "target_group_arn_suffix" {
  value = aws_lb_target_group.app.arn_suffix
}

output "task_execution_role_name" {
  value = aws_iam_role.execution.name
}

output "admin_token_parameter" {
  description = "Read the token with: aws ssm get-parameter --with-decryption --name <this>"
  value       = aws_ssm_parameter.admin_token.name
}
