# One dashboard per environment. The first three dashboards in an account are
# free; dev and prod use two.

data "aws_region" "current" {}

locals {
  region = data.aws_region.current.region

  ratio_expression = "IF(req >= ${var.min_requests}, (FILL(t5xx, 0) + FILL(lb5xx, 0)) / req, 0)"

  widgets = [
    {
      type = "text", x = 0, y = 0, width = 24, height = 2
      properties = {
        markdown = "## ${var.name}\nAvailability SLO: **${format("%g", var.slo_target * 100)}%** of requests without a 5xx over 30 days (error budget ${format("%g", local.error_budget * 100)}%). Burn-rate alerts: fast (14.4x over 1 h and 5 min, page), slow (6x over 6 h and 30 min, ticket)."
      }
    },
    {
      type = "metric", x = 0, y = 2, width = 12, height = 6
      properties = {
        title  = "Requests and 5xx (per minute)"
        region = local.region
        stat   = "Sum"
        period = 60
        metrics = [
          ["AWS/ApplicationELB", "RequestCount", "LoadBalancer", var.alb_arn_suffix, { label = "requests" }],
          [".", "HTTPCode_Target_5XX_Count", ".", ".", "TargetGroup", var.target_group_arn_suffix, { label = "target 5xx", color = "#d62728" }],
          [".", "HTTPCode_ELB_5XX_Count", ".", ".", { label = "load balancer 5xx", color = "#ff7f0e" }],
        ]
      }
    },
    {
      type = "metric", x = 12, y = 2, width = 12, height = 6
      properties = {
        title  = "Error ratio (5 min) against the fast-burn threshold"
        region = local.region
        period = 300
        yAxis  = { left = { min = 0 } }
        metrics = [
          [{ expression = local.ratio_expression, id = "ratio", label = "5xx ratio" }],
          ["AWS/ApplicationELB", "RequestCount", "LoadBalancer", var.alb_arn_suffix, { id = "req", stat = "Sum", visible = false }],
          [".", "HTTPCode_Target_5XX_Count", ".", ".", "TargetGroup", var.target_group_arn_suffix, { id = "t5xx", stat = "Sum", visible = false }],
          [".", "HTTPCode_ELB_5XX_Count", ".", var.alb_arn_suffix, { id = "lb5xx", stat = "Sum", visible = false }],
        ]
        annotations = {
          horizontal = [{ label = "fast burn (14.4x)", value = 14.4 * local.error_budget, color = "#d62728" }]
        }
      }
    },
    {
      type = "metric", x = 0, y = 8, width = 12, height = 6
      properties = {
        title  = "Response time at the load balancer (seconds)"
        region = local.region
        period = 60
        metrics = [
          ["AWS/ApplicationELB", "TargetResponseTime", "LoadBalancer", var.alb_arn_suffix, "TargetGroup", var.target_group_arn_suffix, { stat = "p50", label = "p50" }],
          ["...", { stat = "p99", label = "p99" }],
        ]
        annotations = {
          horizontal = [{ label = "p99 alert", value = var.latency_p99_seconds }]
        }
      }
    },
    {
      type = "metric", x = 12, y = 8, width = 12, height = 6
      properties = {
        title  = "Healthy tasks, CPU and memory"
        region = local.region
        period = 60
        metrics = [
          ["AWS/ApplicationELB", "HealthyHostCount", "LoadBalancer", var.alb_arn_suffix, "TargetGroup", var.target_group_arn_suffix, { stat = "Minimum", label = "healthy tasks" }],
          ["AWS/ECS", "CPUUtilization", "ClusterName", var.cluster_name, "ServiceName", var.service_name, { stat = "Average", label = "CPU %", yAxis = "right" }],
          [".", "MemoryUtilization", ".", ".", ".", ".", { stat = "Average", label = "memory %", yAxis = "right" }],
        ]
      }
    },
    {
      type = "log", x = 0, y = 14, width = 24, height = 6
      properties = {
        title  = "Latest 5xx responses"
        region = local.region
        query  = "SOURCE '${var.log_group_name}' | fields @timestamp, method, path, status, duration_ms, version | filter msg = \"request\" and status >= 500 | sort @timestamp desc | limit 20"
        view   = "table"
      }
    },
  ]
}

resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = var.name
  dashboard_body = jsonencode({ widgets = local.widgets })
}
