# 7. Least-privilege deploy roles with a permissions boundary

Status: accepted. Supersedes the AdministratorAccess part of ADR 5.

## Context

Since Unit 10 the CI apply roles had AdministratorAccess. Anyone able to run a
job in the `dev` GitHub environment could do anything in the account: create
IAM users with keys, launch expensive instances, or change the CI roles
themselves.

The deploy roles must create IAM roles (the task and execution roles). An
unrestricted `iam:CreateRole` plus `iam:PutRolePolicy` is equivalent to
administrator access: create a role with `*:*` and assume it.

## Decision

- Each environment gets its own deploy policy (`bootstrap/ci-permissions.tf`):
  the services the stack uses, in one region; networking actions only for EC2;
  state objects under `envs/<env>/` only; only dev may push images.
- IAM actions are limited to roles named `slo-service-<env>-*`, and creating or
  changing them requires the `slo-service-workload-boundary` permissions boundary.
  Removing a boundary is explicitly denied.
- The boundary allows only what a task needs: pull from the registry, write its
  logs, read its parameters.
- The task execution role's policy lists exactly those resources instead of
  using the AWS managed `AmazonECSTaskExecutionRolePolicy`.

## Consequences

- A compromised dev pipeline can't touch prod, the CI roles, or anything outside
  the project's services, and can't create a role more powerful than the boundary.
- `ecs:*`, `elasticloadbalancing:*`, `cloudwatch:*`, `logs:*` and `sns:*` are
  still broad within their services. The next step would be conditions on the
  `Project` tag, which not every action supports.
- The policy was written from the plan, not from a live apply. A missing action
  shows up as an AccessDenied error naming it. IAM Access Analyzer can generate
  a policy from CloudTrail logs of a real run to check this one against.
