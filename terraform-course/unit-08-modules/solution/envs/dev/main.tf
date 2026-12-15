# The container registry for the service image.
resource "aws_ecr_repository" "app" {
  name                 = local.name
  image_tag_mutability = "IMMUTABLE"

  # Lets `terraform destroy` delete the repository even if it still holds images.
  force_delete = true

  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_ecr_lifecycle_policy" "keep_recent" {
  repository = aws_ecr_repository.app.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep the ${var.images_to_keep} newest images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = var.images_to_keep
      }
      action = { type = "expire" }
    }]
  })
}

module "network" {
  source = "../../modules/network"

  name     = local.name
  vpc_cidr = var.vpc_cidr
  az_count = var.az_count
}

module "service" {
  source = "../../modules/service"

  name        = local.name
  environment = var.environment
  vpc_id      = module.network.vpc_id
  subnet_ids  = module.network.public_subnet_ids

  image     = "${aws_ecr_repository.app.repository_url}:${var.image_tag}"
  image_tag = var.image_tag

  container_port   = var.container_port
  desired_count    = var.desired_count
  task_cpu         = var.task_cpu
  task_memory      = var.task_memory
  fail_rate        = var.fail_rate
  extra_latency_ms = var.extra_latency_ms
}
