output "state_bucket" {
  description = "Put this name in every backend.hcl."
  value       = aws_s3_bucket.state.bucket
}
