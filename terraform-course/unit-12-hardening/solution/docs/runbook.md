# Runbook: slo-service

## SLO fast or slow burn

The service is failing more than 7.2% (fast) or 3% (slow) of requests.

1. **Open the dashboard** (`terraform -chdir=envs/<env> output dashboard_url`).
   Look at the requests and 5xx graph. Is it target 5xx (the service answered
   500) or load balancer 5xx (no healthy task, or a task crashed mid-request)?
2. **Did something change?** Check recent deploys: the Actions tab, or
   `aws ecs describe-services --cluster slo-service-<env> --services slo-service-<env> --query 'services[0].deployments'`.
   A deploy in the last hour is the first suspect.
3. **Read the errors.** CloudWatch > Logs Insights > saved query
   `slo-service-<env>/5xx requests`. Group by `version`: if only the new
   version fails, it's the deploy.
4. **Mitigate first, then investigate.** Roll back to the last good image:
   `make up ENV=<env> TAG=<previous 12-character tag>`. In CI: revert the pull request.
5. **Game day?** If `fail_rate` or `extra_latency_ms` is not 0 in the task
   definition, someone is running a game day. Check before rolling back.
6. Write it up in `docs/game-days/` or as a postmortem, even when it was small.

## No healthy tasks

Load balancer has no target passing `/healthz`.

1. `aws ecs describe-services ...` (as above): look at `events` for "unable to
   place task", "CannotPullContainerError" or failed health checks.
2. CannotPullContainerError: the tag doesn't exist in ECR, or the task can't
   reach ECR (check the task security group still allows outbound 443).
3. Tasks start then stop: read the log group `/ecs/slo-service-<env>` for the
   startup error. `bad configuration` means a game-day variable is out of range.

## p99 latency

1. Dashboard: is it all requests (p50 up too) or only the tail?
2. Saved query `slo-service-<env>/latency by version`.
3. CPU near 100% on the dashboard means the task is too small for the load:
   raise `task_cpu` in `envs/<env>/main.tf` or `desired_count`.
