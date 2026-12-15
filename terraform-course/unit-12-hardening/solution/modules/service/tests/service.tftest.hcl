# Unit tests for the service module with a mocked AWS provider.
# Run `terraform test` from modules/service. Nothing is created.

mock_provider "random" {}

mock_provider "aws" {
  # The real data source returns JSON; the mock's random string would be
  # rejected where a policy document is expected, so give it valid JSON.
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
}

# The container definition includes the parameter's ARN, which AWS assigns at
# apply time. Give it a fixed value during plan so the assertions below can
# read the container definition.
override_resource {
  target          = aws_ssm_parameter.admin_token
  override_during = plan
  values = {
    arn = "arn:aws:ssm:ap-southeast-1:123456789012:parameter/slo-service/dev/admin-token"
  }
}

variables {
  name        = "test-svc"
  environment = "dev"
  vpc_id      = "vpc-12345678"
  subnet_ids  = ["subnet-aaaa1111", "subnet-bbbb2222"]
  image       = "123456789012.dkr.ecr.ap-southeast-1.amazonaws.com/test:abc123"
  image_tag   = "abc123"

  ecr_repository_arn = "arn:aws:ecr:ap-southeast-1:123456789012:repository/test"
}

run "container_definition" {
  command = plan

  assert {
    condition     = jsondecode(aws_ecs_task_definition.app.container_definitions)[0].image == var.image
    error_message = "the container must run the image passed in"
  }

  assert {
    condition     = jsondecode(aws_ecs_task_definition.app.container_definitions)[0].readonlyRootFilesystem == true
    error_message = "the root filesystem must be read-only"
  }

  assert {
    condition     = aws_ecs_task_definition.app.runtime_platform[0].cpu_architecture == "ARM64"
    error_message = "tasks run on ARM64 (Graviton)"
  }
}

run "health_check_and_deploys" {
  command = plan

  assert {
    condition     = aws_lb_target_group.app.health_check[0].path == "/healthz"
    error_message = "the load balancer must check /healthz"
  }

  assert {
    condition     = aws_ecs_service.app.deployment_circuit_breaker[0].rollback
    error_message = "failed deploys must roll back"
  }
}

run "tasks_only_reachable_from_alb" {
  command = plan

  assert {
    condition     = aws_vpc_security_group_ingress_rule.tasks_from_alb.cidr_ipv4 == null
    error_message = "the task security group must not accept traffic from an IP range"
  }
}

run "rejects_one_subnet" {
  command = plan

  variables {
    subnet_ids = ["subnet-aaaa1111"]
  }

  expect_failures = [var.subnet_ids]
}

run "admin_token_is_write_only" {
  command = plan

  assert {
    condition     = aws_ssm_parameter.admin_token.type == "SecureString"
    error_message = "the admin token must be a SecureString"
  }

  assert {
    condition     = jsondecode(aws_ecs_task_definition.app.container_definitions)[0].secrets[0].name == "ADMIN_TOKEN"
    error_message = "the token must reach the container through ECS secrets, not environment"
  }

  assert {
    condition     = !contains([for e in jsondecode(aws_ecs_task_definition.app.container_definitions)[0].environment : e.name], "ADMIN_TOKEN")
    error_message = "the token must not appear as a plain environment variable"
  }
}

run "boundary_on_every_role" {
  command = plan

  variables {
    permissions_boundary_arn = "arn:aws:iam::123456789012:policy/boundary"
  }

  assert {
    condition     = aws_iam_role.execution.permissions_boundary == var.permissions_boundary_arn && aws_iam_role.task.permissions_boundary == var.permissions_boundary_arn
    error_message = "both roles must carry the permissions boundary"
  }
}
