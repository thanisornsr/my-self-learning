# The container registry for the service image (used from Unit 7).
resource "aws_ecr_repository" "app" {
  name                 = "slo-service-dev"
  image_tag_mutability = "IMMUTABLE"

  # Lets `terraform destroy` delete the repository even if it still holds images.
  force_delete = true

  image_scanning_configuration {
    scan_on_push = true
  }
}

# Keep only the 10 newest images. This resource refers to the repository above,
# so Terraform creates the repository first.
resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep the 10 newest images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 10
      }
      action = { type = "expire" }
    }]
  })
}
