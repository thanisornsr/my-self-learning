output "state_bucket" {
  description = "Put this name in every backend.hcl."
  value       = aws_s3_bucket.state.bucket
}

output "ecr_repository_url" {
  description = "Push images here. Shared by dev and prod."
  value       = aws_ecr_repository.app.repository_url
}

# Store these as GitHub repository variables (Settings > Secrets and variables >
# Actions > Variables). Role ARNs contain the account ID, which is why they go in
# GitHub settings and not in the repo.
output "ci_role_arns" {
  value = { for k, r in aws_iam_role.ci : k => r.arn }
}
