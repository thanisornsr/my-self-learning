# One image registry shared by every environment. An image is built once, tested
# in dev, and the same image (same tag, same digest) is then deployed to prod.
#
# It lives here, not in an environment folder, because it must outlive
# `make down`: destroying dev should not delete the images prod runs.
resource "aws_ecr_repository" "app" {
  name                 = "slo-service"
  image_tag_mutability = "IMMUTABLE"

  # KMS with the AWS managed key for ECR. Encryption can only be chosen when
  # the repository is created, so adding this in Unit 12 replaces the
  # repository: read the plan, then push the image again.
  encryption_configuration {
    encryption_type = "KMS"
  }

  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep the 20 newest images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 20
      }
      action = { type = "expire" }
    }]
  })
}
