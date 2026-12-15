# 2. Public subnets, no NAT gateway

Status: accepted

## Context

The usual AWS layout puts tasks in private subnets and gives them a NAT gateway
for outbound traffic (pulling images, sending logs). A NAT gateway is billed for
every hour it exists plus every gigabyte it processes, whether or not anything
uses it. That alone is more than this project's $10 monthly budget.

## Decision

Run the tasks in public subnets with public IPs. Lock them down with security
groups: the task group accepts traffic only from the load balancer's group, and
allows outbound HTTPS only.

## Consequences

- The idle cost of the network is zero.
- Each running task has a public IPv4 address, which AWS bills per hour. With one
  or two small tasks that is cents per day, and nothing when destroyed.
- The tasks are reachable from the internet only if a security group rule allows
  it. A mistaken rule exposes them directly, which a private subnet would prevent.
  Checks in CI (Unit 12) look for open ingress rules.
- Moving to private subnets later means adding subnets, a NAT gateway or VPC
  endpoints, and changing one input of the service module.
