# 6. SLO alerts from load balancer metrics, in CloudWatch

Status: accepted

## Context

The service needs an availability SLO with alerts, defined in Terraform. Options:
Prometheus and Grafana scraping the service's `/metrics`, custom CloudWatch
metrics published by the service, or the metrics the load balancer already
publishes to CloudWatch.

## Decision

Compute the SLI from the load balancer's free CloudWatch metrics with metric
math, and alert with multiwindow burn-rate alarms combined by composite alarms.
Everything is in `modules/observability`.

## Consequences

- Nothing to run or pay for besides the alarms themselves, and nothing to keep
  up: the stack is destroyed nightly and comes back with its alerts.
- The SLI includes failures the service can't report itself (no healthy target).
- CloudWatch can't express "rolling 30 days" in an alarm, so the remaining
  error budget is read from the dashboard, not alerted on.
- `/metrics` in the service stays unused in AWS. It's there for local debugging
  and the optional Prometheus and Grafana stretch exercise.
