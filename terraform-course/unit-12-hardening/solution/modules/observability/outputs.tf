output "alert_topic_arn" {
  value = aws_sns_topic.alerts.arn
}

output "dashboard_url" {
  value = "https://${local.region}.console.aws.amazon.com/cloudwatch/home?region=${local.region}#dashboards/dashboard/${aws_cloudwatch_dashboard.main.dashboard_name}"
}

output "burn_alarm_names" {
  value = { for k, a in aws_cloudwatch_composite_alarm.burn : k => a.alarm_name }
}

output "burn_thresholds" {
  description = "Error-ratio threshold of each burn-rate alert, for checking the arithmetic."
  value       = { for k, a in local.burn_alerts : k => a.burn_rate * local.error_budget }
}
