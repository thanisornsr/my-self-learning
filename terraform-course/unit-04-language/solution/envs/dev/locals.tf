locals {
  name = "${var.project}-${var.environment}"

  # The first az_count zones in the region, for example ["ap-southeast-1a", "ap-southeast-1b"].
  azs = slice(data.aws_availability_zones.available.names, 0, var.az_count)

  # One /24 public subnet per zone: 10.20.0.0/24, 10.20.1.0/24, ...
  # Unit 6 creates real subnets from this map.
  public_subnets = { for i, az in local.azs : az => cidrsubnet(var.vpc_cidr, 24 - tonumber(split("/", var.vpc_cidr)[1]), i) }
}
