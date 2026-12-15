# 5. CI with OIDC roles, and a nightly teardown

Status: accepted

## Context

Changes should reach AWS only through reviewed pull requests, and CI needs AWS
credentials to plan and apply. Access keys stored as GitHub secrets never
expire and can leak through logs or a compromised action. The deployed
environments also cost money for every hour they run.

## Decision

- GitHub Actions gets credentials through OIDC: AWS trusts GitHub's token issuer,
  and each IAM role trusts an exact `sub` claim.
  - `ci-plan`: read-only, assumable from any pull request in this repo.
  - `ci-apply-dev` / `ci-apply-prod`: assumable only from jobs in the GitHub
    environment of the same name (or its `-teardown` twin). Those environments
    accept only the `main` branch, and `prod` needs a reviewer.
- Pull requests run checks and a plan for both environments. Merging to `main`
  builds the image once, applies dev, smoke-tests it, then waits for approval
  to apply the same image to prod.
- A scheduled workflow destroys both environments every night.

## Consequences

- No long-lived AWS credentials exist anywhere. A leaked token is useless within an hour.
- A pull request can't change anything in AWS, only read. Even so, a plan runs
  code from the pull request (providers, `external` data sources), so the repo
  requires approval before running workflows for outside contributors.
- The plan reviewed on the pull request and the apply on `main` are separate
  runs. If `main` moved in between, the apply can differ from what was reviewed.
  Teams that need an exact match save the plan file as an artifact and apply
  that; this project accepts the gap.
- Apply roles start with AdministratorAccess and are narrowed in Unit 12.
- Anything deployed is gone by the next morning. That's the point: idle cost is zero.
