# 1. Define all infrastructure in Terraform, on AWS

Status: accepted

## Context

The service needs a network, compute, IAM, logs, dashboards and alerts. Built by hand in
the console, none of that can be reviewed, repeated in a second environment, or rebuilt
after a mistake.

## Decision

Every cloud resource is defined in Terraform and changed only through `terraform apply`.
The cloud is AWS. The only things created by hand are the account itself, the first
admin user and the budget alarm, and the budget is imported into Terraform later.

## Consequences

- Changes are reviewed as pull requests and the plan shows exactly what will change.
- The whole stack can be destroyed when idle and recreated in minutes, so it costs nothing at rest.
- Someone who clicks a change in the console creates drift, and the next plan will try to undo it.
