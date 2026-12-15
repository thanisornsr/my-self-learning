# terraform-aws-slo-service

A small Go HTTP service on AWS, with its network, compute, IAM, logs, dashboards,
alerts and an availability SLO all defined in Terraform.

Status: work in progress.

## What's here

| Path | What it is |
| --- | --- |
| `README.md` | This file |
| `app/` | The Go service: `/`, `/healthz`, `/metrics` |
| `bootstrap/` | State bucket and budget; applied once per account |
| `envs/dev/` | The dev environment: registry plus the network and service modules |
| `modules/` | `network` and `service`, each with `terraform test` files |
| `docs/decisions/` | Why things are built the way they are |
| `Makefile` | `make up`, `make down`, `make help` |

## Decisions

Recorded in `docs/decisions/` as they're made.
