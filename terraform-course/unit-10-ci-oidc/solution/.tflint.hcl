# tflint finds problems `terraform validate` can't: unused declarations,
# missing types, deprecated syntax, and AWS values that don't exist (such as a
# Fargate CPU size or an instance type with a typo).
config {
  call_module_type = "local"
}

plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

plugin "aws" {
  enabled = true
  version = "0.50.0"
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}
