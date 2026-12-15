# The service: an ECS cluster running one container on Fargate, behind an
# application load balancer, with its security groups and IAM roles.

data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

resource "aws_cloudwatch_log_group" "app" {
  #checkov:skip=CKV_AWS_338:7 days is enough for debugging a demo service; longer retention is billed storage.
  #checkov:skip=CKV_AWS_158:Logs are encrypted at rest by CloudWatch by default; a customer managed key costs money monthly. No personal data is logged.
  name              = "/ecs/${var.name}"
  retention_in_days = var.log_retention_days
}

resource "aws_ecs_cluster" "main" {
  #checkov:skip=CKV_AWS_65:Container Insights metrics are billed; the SLO uses the load balancer's free metrics (ADR 6).
  name = var.name

  # Container Insights publishes extra metrics, which are billed. The SLO uses
  # the load balancer's free metrics instead.
  setting {
    name  = "containerInsights"
    value = "disabled"
  }
}

# --- IAM ---

data "aws_iam_policy_document" "ecs_tasks_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }

    # Only tasks in this account may use the role (prevents the confused-deputy problem).
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

# The execution role is used by ECS itself, before the container starts: to
# pull the image, create the log stream and read the admin token. It gets
# exactly those permissions, on exactly these resources.
resource "aws_iam_role" "execution" {
  name                 = "${var.name}-execution"
  assume_role_policy   = data.aws_iam_policy_document.ecs_tasks_assume.json
  permissions_boundary = var.permissions_boundary_arn
}

data "aws_iam_policy_document" "execution" {
  statement {
    sid       = "EcrAuth"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"] # this action has no resource-level permissions
  }

  statement {
    sid       = "PullImage"
    actions   = ["ecr:BatchCheckLayerAvailability", "ecr:GetDownloadUrlForLayer", "ecr:BatchGetImage"]
    resources = [var.ecr_repository_arn]
  }

  statement {
    sid       = "WriteLogs"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.app.arn}:*"]
  }

  statement {
    sid       = "ReadAdminToken"
    actions   = ["ssm:GetParameters"]
    resources = [aws_ssm_parameter.admin_token.arn]
  }
}

resource "aws_iam_role_policy" "execution" {
  name   = "pull-log-secrets"
  role   = aws_iam_role.execution.id
  policy = data.aws_iam_policy_document.execution.json
}

# The task role is what the code inside the container can do. This service
# calls no AWS APIs, so the role has no policies.
resource "aws_iam_role" "task" {
  name                 = "${var.name}-task"
  assume_role_policy   = data.aws_iam_policy_document.ecs_tasks_assume.json
  permissions_boundary = var.permissions_boundary_arn
}

# --- Admin token ---
#
# An ephemeral resource produces a value during plan or apply that is never
# written to the plan file or to state. The parameter's value_wo ("write-only")
# argument accepts it, sends it to AWS, and stores nothing. Terraform can't
# tell when a write-only value changed, so value_wo_version says when to send
# a new one.

ephemeral "random_password" "admin_token" {
  length  = 32
  special = false
}

resource "aws_ssm_parameter" "admin_token" {
  #checkov:skip=CKV_AWS_337:Encrypted with the AWS managed aws/ssm key; a customer managed key costs money monthly for a low-value game-day token.
  name             = "/slo-service/${var.environment}/admin-token"
  description      = "Bearer token for POST /admin/fault"
  type             = "SecureString"
  value_wo         = ephemeral.random_password.admin_token.result
  value_wo_version = var.admin_token_version
}

# --- Task definition ---

resource "aws_ecs_task_definition" "app" {
  family                   = var.name
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = var.task_cpu
  memory                   = var.task_memory
  execution_role_arn       = aws_iam_role.execution.arn
  task_role_arn            = aws_iam_role.task.arn

  # Graviton (ARM) is cheaper per hour than x86 on Fargate, and matches images
  # built on an Apple Silicon Mac.
  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "ARM64"
  }

  container_definitions = jsonencode([{
    name                   = "app"
    image                  = var.image
    essential              = true
    readonlyRootFilesystem = true
    stopTimeout            = 30

    portMappings = [{
      containerPort = var.container_port
      protocol      = "tcp"
    }]

    # Injected by ECS at start-up from Parameter Store. The task definition
    # holds only the parameter's ARN, never the value.
    secrets = [
      { name = "ADMIN_TOKEN", valueFrom = aws_ssm_parameter.admin_token.arn },
    ]

    environment = [
      { name = "PORT", value = tostring(var.container_port) },
      { name = "ENVIRONMENT", value = var.environment },
      { name = "VERSION", value = var.image_tag },
      { name = "FAIL_RATE", value = tostring(var.fail_rate) },
      { name = "EXTRA_LATENCY_MS", value = tostring(var.extra_latency_ms) },
    ]

    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.app.name
        awslogs-region        = data.aws_region.current.region
        awslogs-stream-prefix = "app"
      }
    }
  }])
}

# --- Load balancer ---

resource "aws_lb" "main" {
  #checkov:skip=CKV_AWS_150:Environments are destroyed every night by design (ADR 5); deletion protection would block that. Nothing on the load balancer holds data.
  #checkov:skip=CKV_AWS_91:Access logs go to S3 and are billed; request metrics and app logs cover this service.
  #checkov:skip=CKV2_AWS_20:No domain, so no certificate and no HTTPS to redirect to (ADR 3).
  #checkov:skip=CKV2_AWS_28:AWS WAF is billed monthly per web ACL and rule; out of budget for a demo.
  name               = var.name
  load_balancer_type = "application"
  internal           = false
  security_groups    = [aws_security_group.alb.id]
  subnets            = var.subnet_ids

  drop_invalid_header_fields = true
}

resource "aws_lb_target_group" "app" {
  #checkov:skip=CKV_AWS_378:Load balancer to task traffic stays inside the VPC; TLS ends at the load balancer in the HTTPS version (ADR 3).
  name        = var.name
  port        = var.container_port
  protocol    = "HTTP"
  target_type = "ip" # Fargate tasks register by IP address
  vpc_id      = var.vpc_id

  # How long a stopping task keeps receiving in-flight requests. The default
  # is 300 seconds, which makes every deploy and destroy slow.
  deregistration_delay = 30

  health_check {
    path                = "/healthz"
    matcher             = "200"
    interval            = 15
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }
}

# Plain HTTP on port 80. HTTPS needs a domain name for the certificate; see
# docs/decisions/0003-http-only.md.
resource "aws_lb_listener" "http" {
  #checkov:skip=CKV_AWS_2:Plain HTTP by decision: no domain for a certificate (ADR 3).
  #checkov:skip=CKV_AWS_103:No TLS listener, so no TLS policy (ADR 3).
  load_balancer_arn = aws_lb.main.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}

# --- Service ---

resource "aws_ecs_service" "app" {
  #checkov:skip=CKV_AWS_333:Tasks need public IPs to reach ECR without a NAT gateway (ADR 2). The task security group admits only the load balancer.
  name            = var.name
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.app.arn
  desired_count   = var.desired_count
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = var.subnet_ids
    security_groups  = [aws_security_group.tasks.id]
    assign_public_ip = true # needed to reach ECR without a NAT gateway
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.app.arn
    container_name   = "app"
    container_port   = var.container_port
  }

  health_check_grace_period_seconds = 30

  # If new tasks keep failing their health checks, stop the deploy and roll
  # back to the last task definition that worked.
  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  # Make `terraform apply` wait until the new tasks are healthy, so a broken
  # deploy fails the apply instead of failing quietly afterwards.
  wait_for_steady_state = true

  # The listener must exist before ECS can register tasks with the target group.
  depends_on = [aws_lb_listener.http]
}

# --- Load balancer: HTTP from anywhere in, only to the tasks out ---

resource "aws_security_group" "alb" {
  name        = "${var.name}-alb"
  description = "Load balancer for ${var.name}"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name}-alb" }
}

resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  #checkov:skip=CKV_AWS_260:This is the public load balancer; accepting HTTP from anywhere is its job.
  security_group_id = aws_security_group.alb.id
  description       = "HTTP from the internet"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "alb_to_tasks" {
  security_group_id            = aws_security_group.alb.id
  description                  = "To the service tasks"
  ip_protocol                  = "tcp"
  from_port                    = var.container_port
  to_port                      = var.container_port
  referenced_security_group_id = aws_security_group.tasks.id
}

# --- Tasks: only the load balancer in; HTTPS out (image pulls, logs) ---

resource "aws_security_group" "tasks" {
  name        = "${var.name}-tasks"
  description = "Service tasks for ${var.name}"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name}-tasks" }
}

resource "aws_vpc_security_group_ingress_rule" "tasks_from_alb" {
  security_group_id            = aws_security_group.tasks.id
  description                  = "From the load balancer only"
  ip_protocol                  = "tcp"
  from_port                    = var.container_port
  to_port                      = var.container_port
  referenced_security_group_id = aws_security_group.alb.id
}

resource "aws_vpc_security_group_egress_rule" "tasks_https" {
  security_group_id = aws_security_group.tasks.id
  description       = "HTTPS to AWS APIs: ECR, CloudWatch Logs"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
}
