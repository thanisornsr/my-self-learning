output "state_bucket" {
  description = "Put this name in every backend.hcl."
  value       = aws_s3_bucket.state.bucket
}

output "ecr_repository_url" {
  description = "Push images here. Shared by dev and prod."
  value       = aws_ecr_repository.app.repository_url
}
