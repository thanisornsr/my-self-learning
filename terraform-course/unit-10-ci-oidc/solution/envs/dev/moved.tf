# Unit 8 moved these resources from this folder into modules. Each block tells
# Terraform the object in state now lives at a new address, so the plan shows
# moves and no destroys. Once every environment has applied them, they can be
# deleted; keeping them costs nothing and helps anyone on an old state.

moved {
  from = aws_vpc.main
  to   = module.network.aws_vpc.main
}

moved {
  from = aws_internet_gateway.main
  to   = module.network.aws_internet_gateway.main
}

moved {
  from = aws_subnet.public
  to   = module.network.aws_subnet.public
}

moved {
  from = aws_route_table.public
  to   = module.network.aws_route_table.public
}

moved {
  from = aws_route.public_internet
  to   = module.network.aws_route.public_internet
}

moved {
  from = aws_route_table_association.public
  to   = module.network.aws_route_table_association.public
}

moved {
  from = aws_default_security_group.default
  to   = module.network.aws_default_security_group.default
}

moved {
  from = aws_cloudwatch_log_group.app
  to   = module.service.aws_cloudwatch_log_group.app
}

moved {
  from = aws_ecs_cluster.main
  to   = module.service.aws_ecs_cluster.main
}

moved {
  from = aws_iam_role.execution
  to   = module.service.aws_iam_role.execution
}

moved {
  from = aws_iam_role_policy_attachment.execution
  to   = module.service.aws_iam_role_policy_attachment.execution
}

moved {
  from = aws_iam_role.task
  to   = module.service.aws_iam_role.task
}

moved {
  from = aws_ecs_task_definition.app
  to   = module.service.aws_ecs_task_definition.app
}

moved {
  from = aws_lb.main
  to   = module.service.aws_lb.main
}

moved {
  from = aws_lb_target_group.app
  to   = module.service.aws_lb_target_group.app
}

moved {
  from = aws_lb_listener.http
  to   = module.service.aws_lb_listener.http
}

moved {
  from = aws_ecs_service.app
  to   = module.service.aws_ecs_service.app
}

moved {
  from = aws_security_group.alb
  to   = module.service.aws_security_group.alb
}

moved {
  from = aws_vpc_security_group_ingress_rule.alb_http
  to   = module.service.aws_vpc_security_group_ingress_rule.alb_http
}

moved {
  from = aws_vpc_security_group_egress_rule.alb_to_tasks
  to   = module.service.aws_vpc_security_group_egress_rule.alb_to_tasks
}

moved {
  from = aws_security_group.tasks
  to   = module.service.aws_security_group.tasks
}

moved {
  from = aws_vpc_security_group_ingress_rule.tasks_from_alb
  to   = module.service.aws_vpc_security_group_ingress_rule.tasks_from_alb
}

moved {
  from = aws_vpc_security_group_egress_rule.tasks_https
  to   = module.service.aws_vpc_security_group_egress_rule.tasks_https
}

# Unit 9: the per-environment registry was replaced by the shared one in
# bootstrap/. Deleting the resource blocks would destroy this registry on the
# next apply, which is what we want here (its images are rebuilt into the
# shared one). To drop a resource from Terraform without destroying it, you
# would write a removed block with destroy = false instead, as Unit 9's lesson
# shows.
