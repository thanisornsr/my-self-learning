# Lets GitHub Actions in one repository get short-lived AWS credentials, with no
# access keys stored in GitHub.
#
# How it works: a workflow asks GitHub for an OIDC token, a signed statement like
# "this is repo X, running for environment prod". It sends the token to AWS STS
# with sts:AssumeRoleWithWebIdentity. STS checks the signature against the
# provider below and the claims against the role's trust policy, then returns
# credentials that expire within the hour.

resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

locals {
  github_sub_prefix = "repo:${var.github_repository}"

  # Who may assume each role, matched against the token's "sub" claim.
  #  - plan: any pull request in this repo
  #  - apply-<env>: only a job that runs in the GitHub environment <env> or
  #    <env>-teardown. Those environments only accept the main branch, and
  #    prod also needs a reviewer (set up in GitHub, Unit 10).
  ci_roles = {
    plan       = ["${local.github_sub_prefix}:pull_request"]
    apply-dev  = ["${local.github_sub_prefix}:environment:dev", "${local.github_sub_prefix}:environment:dev-teardown"]
    apply-prod = ["${local.github_sub_prefix}:environment:prod", "${local.github_sub_prefix}:environment:prod-teardown"]
  }
}

data "aws_iam_policy_document" "github_assume" {
  for_each = local.ci_roles

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    # StringEquals, not StringLike with wildcards: a loose pattern such as
    # "repo:me/*" would let every repository you own deploy here.
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = each.value
    }
  }
}

resource "aws_iam_role" "ci" {
  for_each = local.ci_roles

  name                 = "slo-service-ci-${each.key}"
  assume_role_policy   = data.aws_iam_policy_document.github_assume[each.key].json
  max_session_duration = 3600
}

# --- What each role may do ---
#
# Plan reads everything (ReadOnlyAccess) and may take the state lock.
# Apply needs to create IAM roles, networks and services. For now it gets
# AdministratorAccess, limited by who can assume it. Unit 12 replaces this with
# a policy that lists only what this project needs.

resource "aws_iam_role_policy_attachment" "plan_read_only" {
  role       = aws_iam_role.ci["plan"].name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

resource "aws_iam_role_policy_attachment" "apply_admin" {
  for_each = toset(["apply-dev", "apply-prod"])

  role       = aws_iam_role.ci[each.key].name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

# With use_lockfile = true, Terraform takes the lock by writing
# <key>.tflock next to the state file, so even plan needs to write and delete it.
data "aws_iam_policy_document" "plan_state_lock" {
  statement {
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.state.arn]
  }

  statement {
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.state.arn}/envs/*"]
  }

  statement {
    actions   = ["s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.state.arn}/envs/*.tflock"]
  }
}

resource "aws_iam_role_policy" "plan_state_lock" {
  name   = "terraform-state-lock"
  role   = aws_iam_role.ci["plan"].id
  policy = data.aws_iam_policy_document.plan_state_lock.json
}
