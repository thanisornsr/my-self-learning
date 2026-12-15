# terraform-aws-slo-service

A small Go HTTP service on AWS, with its network, compute, IAM, logs, dashboards,
alerts and an availability SLO all defined in Terraform.

Status: work in progress.

## What's here

| Path | What it is |
| --- | --- |
| `README.md` | This file |
| `app/` | The Go service: `/`, `/healthz`, `/metrics` |
| `bootstrap/` | Account-wide, long-lived: state bucket, budget, shared image registry |
| `envs/dev/`, `envs/prod/` | One folder and one state file per environment |
| `modules/` | `network`, `service` and `observability`, each with `terraform test` files |
| `.github/workflows/` | `terraform.yml`: checks and plans on pull requests, deploys on merge. `teardown.yml`: nightly destroy |
| `docs/decisions/` | Why things are built the way they are |
| `docs/slo.md`, `docs/runbook.md` | The SLO and what to do when its alert fires |
| `Makefile` | `make up`, `make down`, `make help` |

## Decisions

Recorded in `docs/decisions/` as they're made.
