# terraform-aws-slo-service

A small Go HTTP service on AWS, run like a production service: network, compute,
IAM, logs, dashboards, alerts and an availability SLO all defined in Terraform,
deployed by a GitHub Actions pipeline that holds no AWS keys.

The service itself is deliberately tiny. The point is everything around it.

## Architecture

```mermaid
flowchart LR
  dev[Developer] -- pull request --> gh[GitHub Actions]
  gh -- "checks, tests, checkov, plan (read-only role)" --> aws
  gh -- "merge: build image, apply dev, smoke test" --> aws
  gh -- "approval: apply prod (same image)" --> aws

  subgraph aws[AWS account, ap-southeast-1]
    subgraph boot[bootstrap: applied once]
      s3[(S3 state bucket)]
      ecr[(ECR registry)]
      oidc[OIDC provider + CI roles]
      budget[Budget alarm]
    end
    subgraph env[envs/dev and envs/prod]
      alb[Application Load Balancer] --> task1[Fargate task]
      alb --> task2[Fargate task, prod only]
      task1 --> logs[CloudWatch Logs]
      alb -- metrics --> cw[CloudWatch: SLO burn-rate alarms, dashboard]
      cw --> sns[SNS] --> mail[Email]
    end
  end
  user[Client] -- HTTP --> alb
```

Two public subnets in two availability zones, no NAT gateway; tasks have public
IPs but their security group only admits the load balancer
([ADR 2](docs/decisions/0002-public-subnets-no-nat.md)).

## Repository layout

| Path | What it is |
| --- | --- |
| `app/` | The Go service: `GET /`, `GET /healthz`, `GET /metrics`, `POST /admin/fault` |
| `bootstrap/` | Account-wide, long-lived: state bucket, budget, image registry, OIDC provider, CI roles and their policies |
| `modules/network` | VPC, public subnets across zones, routing |
| `modules/service` | ECS cluster, task definition, Fargate service, load balancer, security groups, IAM roles, admin token |
| `modules/observability` | SLO burn-rate alarms, latency and health alarms, SNS, dashboard, saved log queries |
| `envs/dev`, `envs/prod` | One root module and one state file per environment |
| `.github/workflows/` | `terraform.yml` (checks, plan, deploy) and `teardown.yml` (nightly destroy) |
| `docs/` | Decision records, the SLO, the runbook, game-day write-ups |

Every module has `terraform test` files that run against a mocked provider,
so they need no AWS access.

## The SLO

**99.5% of requests succeed (non-5xx at the load balancer) over 30 days.**
Alerts use the multiwindow, multi-burn-rate method from the Google SRE Workbook:
a page at 14.4x burn (1 hour and 5 minutes), a ticket at 6x (6 hours and 30
minutes). Why 99.5% and how the numbers work: [docs/slo.md](docs/slo.md).
What to do when it fires: [docs/runbook.md](docs/runbook.md).

## Decisions

| # | Decision |
| --- | --- |
| [1](docs/decisions/0001-terraform-on-aws.md) | All infrastructure in Terraform, on AWS |
| [2](docs/decisions/0002-public-subnets-no-nat.md) | Public subnets, no NAT gateway |
| [3](docs/decisions/0003-http-only.md) | Plain HTTP on the load balancer |
| [4](docs/decisions/0004-environments-as-directories.md) | One directory per environment, not workspaces |
| [5](docs/decisions/0005-ci-with-oidc-and-nightly-teardown.md) | CI with OIDC roles, and a nightly teardown |
| [6](docs/decisions/0006-slo-from-load-balancer-metrics.md) | SLO alerts from load balancer metrics, in CloudWatch |
| [7](docs/decisions/0007-least-privilege-deploy-roles.md) | Least-privilege deploy roles with a permissions boundary |

## Deploy and destroy

Needs: Terraform 1.17, AWS CLI v2 logged in (`aws sso login`), Docker, Go 1.24.

```sh
# Once per account. The state bucket is created with local state first,
# then the state moves into it.
cp bootstrap/terraform.tfvars.example bootstrap/terraform.tfvars   # your email, your repo
# comment out the backend "s3" block in bootstrap/backend.tf, then:
terraform -chdir=bootstrap init
terraform -chdir=bootstrap apply
# write the state_bucket output into bootstrap/backend.hcl (from backend.hcl.example),
# restore the backend block, then:
terraform -chdir=bootstrap init -migrate-state -backend-config=backend.hcl

# Each environment: copy envs/<env>/backend.hcl.example to backend.hcl and set the bucket name, then
make init            # dev
make up              # build and push the image for this commit, then apply dev
make url             # the service URL
make down            # destroy dev; the registry and state bucket stay

make up ENV=prod     # the same image in prod
```

In normal use the pipeline does all of this: a pull request plans both
environments, a merge deploys dev and then waits for approval to deploy prod.

Pipeline setup (Settings > Secrets and variables > Actions): variables
`AWS_ROLE_PLAN`, `AWS_ROLE_APPLY_DEV`, `AWS_ROLE_APPLY_PROD` (the `ci_role_arns`
output) and `TF_STATE_BUCKET`; secret `ALERT_EMAIL`. GitHub environments `dev`,
`prod` (required reviewer), `dev-teardown` and `prod-teardown`, all limited to `main`.

## Cost

Prices for ap-southeast-1 (Singapore), from the AWS price list, December 2026.

| While running | Per hour |
| --- | --- |
| Application load balancer (plus its 2 public IPv4 addresses) | about $0.035 |
| One Fargate task, ARM, 0.25 vCPU and 0.5 GB (plus its public IPv4) | about $0.017 |
| **dev (1 task)** | **about $0.05** |
| **prod (2 tasks)** | **about $0.07** |

CloudWatch alarms are priced per month: $0.10 per alarm metric and $0.50 per
composite alarm. Each environment has 14 alarm metrics and 2 composite alarms.

When idle (both environments destroyed, which the nightly teardown guarantees):
the state bucket, a few images in ECR and the budget, together a few cents a
month. A budget alarm emails at 50% of $10 actual and 100% forecast.

## Game day

`make traffic` sends steady requests; `make up FAIL_RATE=0.2` (or
`POST /admin/fault` with the token from Parameter Store) fails 20% of them on
purpose. Write-ups are in [docs/game-days/](docs/game-days/).

## Security notes

- No AWS keys anywhere: people log in through IAM Identity Center, CI through OIDC.
- The plan role is read-only. Each apply role is trusted only from its GitHub
  environment, can touch only its own environment's state and roles, and can
  only create roles that carry a permissions boundary.
- The admin token is generated by an ephemeral resource and written with a
  write-only argument, so it is never in the plan or the state. It is still
  readable in Parameter Store by any role allowed `ssm:GetParameter` on it,
  which includes the read-only plan role.
- Every pull request runs gitleaks over the full history and checkov over the
  Terraform. Accepted checkov findings are skipped in the code with a reason.
- Actions are pinned to commit SHAs; Dependabot proposes updates.

---

I learned Terraform for this with a course I built with AI: COURSE_LINK
