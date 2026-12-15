# Alerts, an availability SLO, a dashboard and saved log queries for one
# service behind an application load balancer.
#
# SLI (service level indicator): the fraction of requests that did not fail
# with a 5xx, measured at the load balancer:
#
#   1 - (target 5xx + load balancer 5xx) / requests
#
# Counting load balancer 5xx matters: when no task is healthy, the load
# balancer answers 503 itself, and the target never sees the request.
#
# Alerts follow the multiwindow, multi-burn-rate method from the Google SRE
# Workbook, chapter "Alerting on SLOs". A burn rate of 1 spends the error budget
# in exactly 30 days. Each alert needs a long window (is this real?) and a
# short window (is it still happening?) to both be over the threshold.

locals {
  error_budget = 1 - var.slo_target

  burn_alerts = {
    # Burn rate 14.4 for 1 hour spends 2% of a 30-day budget: page someone.
    fast = { burn_rate = 14.4, long_period = 3600, short_period = 300, severity = "page" }
    # Burn rate 6 for 6 hours spends 5% of the budget: a ticket for working hours.
    slow = { burn_rate = 6, long_period = 21600, short_period = 1800, severity = "ticket" }
  }

  # Every (alert, window) pair becomes one metric alarm.
  windows = merge([
    for k, a in local.burn_alerts : {
      "${k}-long"  = { alert = k, period = a.long_period, threshold = a.burn_rate * local.error_budget }
      "${k}-short" = { alert = k, period = a.short_period, threshold = a.burn_rate * local.error_budget }
    }
  ]...)

  alb_dims = { LoadBalancer = var.alb_arn_suffix }
  tg_dims  = { LoadBalancer = var.alb_arn_suffix, TargetGroup = var.target_group_arn_suffix }

  alarm_actions = [aws_sns_topic.alerts.arn]
}

# --- Where alerts go ---

resource "aws_sns_topic" "alerts" {
  #checkov:skip=CKV_AWS_26:Encrypting with the AWS managed aws/sns key stops CloudWatch alarms from publishing (its key policy can't grant CloudWatch access). A customer managed key would work but costs money monthly. Alert text holds no secrets.
  name = "${var.name}-alerts"
}

# AWS sends a confirmation email; alerts arrive only after you click the link.
# Terraform can't click it for you, so this subscription shows as pending until then.
resource "aws_sns_topic_subscription" "email" {
  # CI passes "" when the ALERT_EMAIL secret is unset, so treat "" like null.
  # The email is sensitive and count can't be; whether it is set is not secret.
  count = nonsensitive(var.alert_email == null || var.alert_email == "") ? 0 : 1

  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# --- SLO burn-rate alarms ---

resource "aws_cloudwatch_metric_alarm" "error_ratio" {
  for_each = local.windows

  alarm_name        = "${var.name}-error-ratio-${each.key}"
  alarm_description = "5xx ratio over ${each.value.period / 60} min is above ${format("%.2f", each.value.threshold * 100)}% (${each.value.alert} burn). Part of a composite alarm; notifies nobody on its own."

  comparison_operator = "GreaterThanThreshold"
  threshold           = each.value.threshold
  evaluation_periods  = 1
  # No traffic means no errors, not "unknown".
  treat_missing_data = "notBreaching"

  metric_query {
    id          = "ratio"
    label       = "5xx ratio"
    expression  = "IF(req >= ${var.min_requests}, (FILL(t5xx, 0) + FILL(lb5xx, 0)) / req, 0)"
    return_data = true
  }

  metric_query {
    id = "req"
    metric {
      namespace   = "AWS/ApplicationELB"
      metric_name = "RequestCount"
      dimensions  = local.alb_dims
      period      = each.value.period
      stat        = "Sum"
    }
  }

  metric_query {
    id = "t5xx"
    metric {
      namespace   = "AWS/ApplicationELB"
      metric_name = "HTTPCode_Target_5XX_Count"
      dimensions  = local.tg_dims
      period      = each.value.period
      stat        = "Sum"
    }
  }

  metric_query {
    id = "lb5xx"
    metric {
      namespace   = "AWS/ApplicationELB"
      metric_name = "HTTPCode_ELB_5XX_Count"
      dimensions  = local.alb_dims
      period      = each.value.period
      stat        = "Sum"
    }
  }
}

# The alert itself: both windows over the threshold. Only these notify.
resource "aws_cloudwatch_composite_alarm" "burn" {
  for_each = local.burn_alerts

  alarm_name        = "${var.name}-slo-${each.key}-burn"
  alarm_description = "${upper(each.value.severity)}: the ${format("%g", var.slo_target * 100)}% availability SLO is burning error budget at over ${each.value.burn_rate}x. Runbook: docs/runbook.md"

  alarm_rule = join(" AND ", [
    "ALARM(\"${aws_cloudwatch_metric_alarm.error_ratio["${each.key}-long"].alarm_name}\")",
    "ALARM(\"${aws_cloudwatch_metric_alarm.error_ratio["${each.key}-short"].alarm_name}\")",
  ])

  alarm_actions = local.alarm_actions
  ok_actions    = local.alarm_actions
}

# --- Latency: a plain threshold alert, not an SLO ---

resource "aws_cloudwatch_metric_alarm" "latency_p99" {
  alarm_name        = "${var.name}-latency-p99"
  alarm_description = "p99 response time above ${var.latency_p99_seconds * 1000} ms for 15 minutes."

  namespace          = "AWS/ApplicationELB"
  metric_name        = "TargetResponseTime"
  dimensions         = local.tg_dims
  extended_statistic = "p99"
  period             = 300
  evaluation_periods = 3

  comparison_operator = "GreaterThanThreshold"
  threshold           = var.latency_p99_seconds
  treat_missing_data  = "notBreaching"
  # With very few requests, p99 is just the slowest one. Don't alarm on that.
  evaluate_low_sample_count_percentiles = "ignore"

  alarm_actions = local.alarm_actions
  ok_actions    = local.alarm_actions
}

# No healthy task at all: the service is down whatever the ratio says
# (with no traffic, the ratio alarms can't see it).
resource "aws_cloudwatch_metric_alarm" "no_healthy_tasks" {
  alarm_name        = "${var.name}-no-healthy-tasks"
  alarm_description = "No task has passed the load balancer health check for 3 minutes."

  namespace          = "AWS/ApplicationELB"
  metric_name        = "HealthyHostCount"
  dimensions         = local.tg_dims
  statistic          = "Maximum"
  period             = 60
  evaluation_periods = 3

  comparison_operator = "LessThanThreshold"
  threshold           = 1
  treat_missing_data  = "breaching"

  alarm_actions = local.alarm_actions
  ok_actions    = local.alarm_actions
}

# --- Saved Logs Insights queries (free; they appear in the console) ---

resource "aws_cloudwatch_query_definition" "errors" {
  name            = "${var.name}/5xx requests"
  log_group_names = [var.log_group_name]
  query_string    = <<-EOT
    fields @timestamp, method, path, status, duration_ms, version
    | filter msg = "request" and status >= 500
    | sort @timestamp desc
    | limit 100
  EOT
}

resource "aws_cloudwatch_query_definition" "latency" {
  name            = "${var.name}/latency by version"
  log_group_names = [var.log_group_name]
  query_string    = <<-EOT
    filter msg = "request"
    | stats count(*) as requests, pct(duration_ms, 50) as p50_ms, pct(duration_ms, 99) as p99_ms by version, bin(5m)
  EOT
}
