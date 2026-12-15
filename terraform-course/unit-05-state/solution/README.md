# terraform-aws-slo-service

A small Go HTTP service on AWS, with its network, compute, IAM, logs, dashboards,
alerts and an availability SLO all defined in Terraform.

Status: work in progress.

## What's here

| Path | What it is |
| --- | --- |
| `README.md` | This file |
| `bootstrap/` | State bucket and budget; applied once per account |
| `envs/dev/` | The dev environment |
| `docs/decisions/` | Why things are built the way they are |
| `Makefile` | `make up` / `make down` (coming) |

## Decisions

Recorded in `docs/decisions/` as they're made.
