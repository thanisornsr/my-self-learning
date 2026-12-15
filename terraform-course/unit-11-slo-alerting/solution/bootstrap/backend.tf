# Partial backend configuration: the bucket name lives in backend.hcl, which git
# ignores. See backend.hcl.example. Run:
#   terraform init -backend-config=backend.hcl
#
# The very first apply of this folder runs with local state (comment this block
# out), because the bucket doesn't exist yet. Unit 5 then moves the state into the
# bucket it just created.
terraform {
  backend "s3" {}
}
