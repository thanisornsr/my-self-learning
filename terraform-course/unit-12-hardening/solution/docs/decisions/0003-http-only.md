# 3. Plain HTTP on the load balancer

Status: accepted

## Context

HTTPS on an application load balancer needs a TLS certificate. AWS Certificate
Manager issues public certificates for free, but only for a domain name you
control. The load balancer's own `*.elb.amazonaws.com` name can't be used.

## Decision

Serve plain HTTP on port 80. The service returns no personal or secret data.

## Consequences

- No domain to buy or DNS to manage, and the stack can be created from scratch
  with one command.
- Traffic between the client and the load balancer is not encrypted. That is
  not acceptable for a real service. With a domain, the change is: a Route 53
  hosted zone, an `aws_acm_certificate` with DNS validation, a port 443 listener,
  and a redirect from port 80 to 443.
