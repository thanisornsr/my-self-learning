# One VPC, one public /24 subnet per zone, an internet gateway, and the
# default security group emptied. No NAT gateway: see
# docs/decisions/0002-public-subnets-no-nat.md in the repo root.

data "aws_availability_zones" "available" {
  #checkov:skip=CKV_AWS_394:Only the first az_count zones are used (slice below), so a new zone in the region changes nothing.
  state = "available"
}

locals {
  azs        = slice(data.aws_availability_zones.available.names, 0, var.az_count)
  vpc_prefix = tonumber(split("/", var.vpc_cidr)[1])

  # 10.20.0.0/16 -> { "ap-southeast-1a" = "10.20.0.0/24", "ap-southeast-1b" = "10.20.1.0/24" }
  public_subnets = { for i, az in local.azs : az => cidrsubnet(var.vpc_cidr, 24 - local.vpc_prefix, i) }
}

resource "aws_vpc" "main" {
  #checkov:skip=CKV2_AWS_11:Flow logs are billed per GB ingested; left out for cost. A real service would turn them on.
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = var.name }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = { Name = var.name }
}

resource "aws_subnet" "public" {
  for_each = local.public_subnets

  vpc_id                  = aws_vpc.main.id
  availability_zone       = each.key
  cidr_block              = each.value
  map_public_ip_on_launch = false

  tags = { Name = "${var.name}-public-${each.key}" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  tags = { Name = "${var.name}-public" }
}

resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.main.id
}

resource "aws_route_table_association" "public" {
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.main.id

  tags = { Name = "${var.name}-default-unused" }
}
