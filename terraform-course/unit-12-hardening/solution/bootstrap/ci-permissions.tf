# Least privilege for the CI deploy roles (Unit 12). Replaces AdministratorAccess.
#
# Each environment's apply role can:
#  - manage the AWS services this project uses, in one region only;
#  - create and change IAM roles named slo-service-<env>-*, and only if they
#    carry the workload permissions boundary below;
#  - read and write its own environment's state and nothing else in the bucket;
#  - (dev only) push images to the shared registry.
#
# What it can't do: touch the other environment's state or roles, change the
# CI roles themselves, create IAM users or access keys, launch EC2 instances,
# or create a role more powerful than the boundary.

data "aws_caller_identity" "current" {}

locals {
  account_id   = data.aws_caller_identity.current.account_id
  environments = toset(["dev", "prod"])
}

# --- Permissions boundary for every role the service creates ---
#
# A boundary is a ceiling: a role's effective permissions are the overlap of its
# own policies and its boundary. Even if CI were tricked into attaching
# AdministratorAccess to a task role, that role could still only do what is
# listed here.

data "aws_iam_policy_document" "workload_boundary" {
  statement {
    sid       = "EcrAuth"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid       = "PullImages"
    actions   = ["ecr:BatchCheckLayerAvailability", "ecr:GetDownloadUrlForLayer", "ecr:BatchGetImage"]
    resources = [aws_ecr_repository.app.arn]
  }

  statement {
    sid       = "WriteServiceLogs"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["arn:aws:logs:${var.region}:${local.account_id}:log-group:/ecs/slo-service-*"]
  }

  statement {
    sid       = "ReadServiceParameters"
    actions   = ["ssm:GetParameters"]
    resources = ["arn:aws:ssm:${var.region}:${local.account_id}:parameter/slo-service/*"]
  }
}

resource "aws_iam_policy" "workload_boundary" {
  name        = "slo-service-workload-boundary"
  description = "Ceiling for roles created by the slo-service deploy pipeline."
  policy      = data.aws_iam_policy_document.workload_boundary.json
}

# --- Deploy policy, one per environment ---

data "aws_iam_policy_document" "deploy" {
  for_each = local.environments

  # The services the stack is built from, in this region only. EC2 is limited
  # to networking actions: no instances, volumes or snapshots.
  statement {
    sid = "ProjectServices"
    actions = [
      "ec2:Describe*",
      "ec2:*Vpc*",
      "ec2:*Subnet*",
      "ec2:*InternetGateway*",
      "ec2:*RouteTable*",
      "ec2:*Route",
      "ec2:*SecurityGroup*",
      "ec2:CreateTags",
      "ec2:DeleteTags",
      "ecs:*",
      "elasticloadbalancing:*",
      "cloudwatch:*",
      "logs:*",
      "sns:*",
    ]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.region]
    }
  }

  statement {
    sid       = "ServiceParameters"
    actions   = ["ssm:PutParameter", "ssm:DeleteParameter", "ssm:GetParameter", "ssm:GetParameters", "ssm:AddTagsToResource", "ssm:RemoveTagsFromResource", "ssm:ListTagsForResource"]
    resources = ["arn:aws:ssm:${var.region}:${local.account_id}:parameter/slo-service/${each.key}/*"]
  }

  statement {
    sid       = "DescribeParameters"
    actions   = ["ssm:DescribeParameters"]
    resources = ["*"]
  }

  # Roles for this environment only, and only with the boundary attached.
  statement {
    sid       = "ManageRolesWithBoundary"
    actions   = ["iam:CreateRole", "iam:PutRolePolicy", "iam:DeleteRolePolicy", "iam:PutRolePermissionsBoundary"]
    resources = ["arn:aws:iam::${local.account_id}:role/slo-service-${each.key}-*"]

    condition {
      test     = "StringEquals"
      variable = "iam:PermissionsBoundary"
      values   = [aws_iam_policy.workload_boundary.arn]
    }
  }

  statement {
    sid = "ReadAndDeleteRoles"
    actions = [
      "iam:GetRole",
      "iam:GetRolePolicy",
      "iam:ListRolePolicies",
      "iam:ListAttachedRolePolicies",
      "iam:ListInstanceProfilesForRole",
      "iam:TagRole",
      "iam:UntagRole",
      "iam:UpdateAssumeRolePolicy",
      "iam:DeleteRole",
    ]
    resources = ["arn:aws:iam::${local.account_id}:role/slo-service-${each.key}-*"]
  }

  # Hand the roles to ECS tasks, and to nothing else.
  statement {
    sid       = "PassRolesToEcsTasks"
    actions   = ["iam:PassRole"]
    resources = ["arn:aws:iam::${local.account_id}:role/slo-service-${each.key}-*"]

    condition {
      test     = "StringEquals"
      variable = "iam:PassedToService"
      values   = ["ecs-tasks.amazonaws.com"]
    }
  }

  # Read the boundary policy (the data source in the environment folder).
  statement {
    sid       = "ReadBoundary"
    actions   = ["iam:GetPolicy", "iam:GetPolicyVersion"]
    resources = [aws_iam_policy.workload_boundary.arn]
  }

  # ECS and load balancers use service-linked roles, created on first use in
  # an account. Allow creating those two and no others.
  statement {
    sid       = "ServiceLinkedRoles"
    actions   = ["iam:CreateServiceLinkedRole"]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "iam:AWSServiceName"
      values   = ["ecs.amazonaws.com", "elasticloadbalancing.amazonaws.com"]
    }
  }

  # A role created under the boundary must keep it.
  statement {
    sid       = "KeepBoundary"
    effect    = "Deny"
    actions   = ["iam:DeleteRolePermissionsBoundary"]
    resources = ["*"]
  }

  statement {
    sid       = "StateList"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.state.arn]
  }

  statement {
    sid       = "OwnStateOnly"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.state.arn}/envs/${each.key}/*"]
  }

  statement {
    sid       = "ReadRegistry"
    actions   = ["ecr:DescribeRepositories", "ecr:DescribeImages", "ecr:ListTagsForResource", "ecr:BatchGetImage", "ecr:GetDownloadUrlForLayer", "ecr:BatchCheckLayerAvailability"]
    resources = [aws_ecr_repository.app.arn]
  }

  statement {
    sid       = "EcrAuth"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  # Only dev builds and pushes images. Prod deploys the image dev already ran.
  dynamic "statement" {
    for_each = each.key == "dev" ? [1] : []

    content {
      sid       = "PushImages"
      actions   = ["ecr:InitiateLayerUpload", "ecr:UploadLayerPart", "ecr:CompleteLayerUpload", "ecr:PutImage"]
      resources = [aws_ecr_repository.app.arn]
    }
  }
}

resource "aws_iam_policy" "deploy" {
  for_each = local.environments

  name        = "slo-service-deploy-${each.key}"
  description = "What the CI apply role for ${each.key} may do."
  policy      = data.aws_iam_policy_document.deploy[each.key].json
}

resource "aws_iam_role_policy_attachment" "deploy" {
  for_each = local.environments

  role       = aws_iam_role.ci["apply-${each.key}"].name
  policy_arn = aws_iam_policy.deploy[each.key].arn
}

output "workload_boundary_arn" {
  value = aws_iam_policy.workload_boundary.arn
}
