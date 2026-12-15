# The prod environment. Settings that differ between environments are the
# literal values in this file; everything else lives in the modules.

locals {
  environment = "prod"
  name        = "slo-service-${local.environment}"
}

# The registry is created in bootstrap/ and shared. Look it up by name instead
# of reading bootstrap's state, so this folder needs no access to that state.
data "aws_ecr_repository" "app" {
  name = "slo-service"
}

data "aws_caller_identity" "current" {}

module "network" {
  source = "../../modules/network"

  name     = local.name
  vpc_cidr = "10.21.0.0/16"
  az_count = 2
}

module "service" {
  source = "../../modules/service"

  name        = local.name
  environment = local.environment
  vpc_id      = module.network.vpc_id
  subnet_ids  = module.network.public_subnet_ids

  image              = "${data.aws_ecr_repository.app.repository_url}:${var.image_tag}"
  image_tag          = var.image_tag
  ecr_repository_arn = data.aws_ecr_repository.app.arn

  # Created in bootstrap/ci-permissions.tf. Built from the account ID instead of
  # looked up, so CI needs no permission to list policies.
  permissions_boundary_arn = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:policy/slo-service-workload-boundary"

  desired_count = 2 # one per zone: losing a zone leaves a task running
  task_cpu      = 256
  task_memory   = 512

  fail_rate        = var.fail_rate
  extra_latency_ms = var.extra_latency_ms
}

module "observability" {
  source = "../../modules/observability"

  name                    = local.name
  alb_arn_suffix          = module.service.alb_arn_suffix
  target_group_arn_suffix = module.service.target_group_arn_suffix
  cluster_name            = module.service.cluster_name
  service_name            = module.service.service_name
  log_group_name          = module.service.log_group_name
  alert_email             = var.alert_email

  slo_target = 0.995
}
