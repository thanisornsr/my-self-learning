# Created by hand with the AWS CLI in Unit 2, brought under Terraform in Unit 5
# with these blocks:
#
#   data "aws_caller_identity" "current" {}
#
#   import {
#     to = aws_budgets_budget.monthly
#     id = "${data.aws_caller_identity.current.account_id}:monthly-budget"
#   }
#
# After the import was applied, both were deleted. They only matter once.
resource "aws_budgets_budget" "monthly" {
  name         = "monthly-budget"
  budget_type  = "COST"
  limit_amount = tostring(var.monthly_budget_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 50
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.budget_email]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "FORECASTED"
    subscriber_email_addresses = [var.budget_email]
  }
}
