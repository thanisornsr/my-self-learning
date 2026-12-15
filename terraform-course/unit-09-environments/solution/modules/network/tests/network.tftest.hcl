# Unit tests for the network module. The AWS provider is mocked, so these run
# without credentials and create nothing: `terraform test` from modules/network.

mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["zone-a", "zone-b", "zone-c"]
    }
  }
}

variables {
  name     = "test"
  vpc_cidr = "10.20.0.0/16"
}

run "two_zones_by_default" {
  command = plan

  assert {
    condition     = length(aws_subnet.public) == 2
    error_message = "expected one subnet per zone, two zones by default"
  }

  assert {
    condition     = output.public_subnet_cidrs == { "zone-a" = "10.20.0.0/24", "zone-b" = "10.20.1.0/24" }
    error_message = "subnet CIDRs are not consecutive /24s from the start of the VPC range"
  }
}

run "three_zones" {
  command = plan

  variables {
    az_count = 3
    vpc_cidr = "10.30.0.0/20"
  }

  assert {
    condition     = output.public_subnet_cidrs["zone-c"] == "10.30.2.0/24"
    error_message = "third subnet should be 10.30.2.0/24"
  }
}

run "rejects_small_vpc" {
  command = plan

  variables {
    vpc_cidr = "10.20.0.0/24"
  }

  expect_failures = [var.vpc_cidr]
}

run "rejects_one_zone" {
  command = plan

  variables {
    az_count = 1
  }

  expect_failures = [var.az_count]
}
