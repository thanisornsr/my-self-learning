# The container registry for the service image (used from Unit 7).
resource "aws_ecr_repository" "app" {
  name                 = local.name
  image_tag_mutability = "IMMUTABLE"

  # Lets `terraform destroy` delete the repository even if it still holds images.
  force_delete = true

  image_scanning_configuration {
    scan_on_push = true
  }
}

# Keep only the newest images. This resource refers to the repository above,
# so Terraform creates the repository first.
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

# Unit 5: the lifecycle policy was renamed. This tells Terraform it is the same
# object, so the plan shows a move instead of a destroy and a create.
moved {
  from = aws_ecr_lifecycle_policy.app
  to   = aws_ecr_lifecycle_policy.keep_recent
}
