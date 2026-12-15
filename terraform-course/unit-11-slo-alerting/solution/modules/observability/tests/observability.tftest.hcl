# Checks the SLO arithmetic and the alarm wiring with a mocked provider.
# Run `terraform test` from modules/observability.

mock_provider "aws" {
  mock_data "aws_region" {
    defaults = {
      region = "ap-southeast-1"
    }
  }
}

variables {
  name                    = "test"
  alb_arn_suffix          = "app/test/0123456789abcdef"
  target_group_arn_suffix = "targetgroup/test/0123456789abcdef"
  cluster_name            = "test"
  service_name            = "test"
  log_group_name          = "/ecs/test"
}

run "burn_thresholds_for_99_5" {
  command = plan

  # Error budget 0.5%: fast burn 14.4 x 0.005 = 7.2%, slow burn 6 x 0.005 = 3%.
  assert {
    condition     = abs(output.burn_thresholds["fast"] - 0.072) < 1e-9 && abs(output.burn_thresholds["slow"] - 0.03) < 1e-9
    error_message = "burn thresholds should be 0.072 (fast) and 0.03 (slow) for a 99.5% SLO"
  }

  assert {
    condition     = length(aws_cloudwatch_metric_alarm.error_ratio) == 4
    error_message = "expected four window alarms: fast and slow, long and short"
  }

  assert {
    condition     = aws_cloudwatch_metric_alarm.error_ratio["fast-long"].metric_query != null
    error_message = "window alarms use metric math"
  }
}

run "windows_have_the_right_periods" {
  command = plan

  assert {
    # Skip the expression query (it has no metric block) with `if`.
    condition = toset([
      for q in aws_cloudwatch_metric_alarm.error_ratio["slow-long"].metric_query : q.metric[0].period if length(q.metric) > 0
    ]) == toset([21600])
    error_message = "the slow burn's long window is 6 hours"
  }
}

run "no_email_means_no_subscription" {
  command = plan

  assert {
    condition     = length(aws_sns_topic_subscription.email) == 0
    error_message = "no subscription without alert_email"
  }
}

run "empty_email_means_no_subscription" {
  command = plan

  variables {
    alert_email = ""
  }

  assert {
    condition     = length(aws_sns_topic_subscription.email) == 0
    error_message = "CI passes \"\" when ALERT_EMAIL is unset; that must not create a subscription"
  }
}

run "email_subscription" {
  command = plan

  variables {
    alert_email = "alerts@example.com"
  }

  assert {
    condition     = aws_sns_topic_subscription.email[0].protocol == "email"
    error_message = "alert_email should create an email subscription"
  }
}

run "rejects_slo_of_100" {
  command = plan

  variables {
    slo_target = 1
  }

  expect_failures = [var.slo_target]
}
