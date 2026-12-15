// Course metadata and the unit list. Every page loads this file before course.js.
// To add or finish a unit, edit UNITS here: the home page, the unit bar and the
// "continue" button all read from it.
const COURSE = {
  "id": "tf",
  "name": "Terraform PRO",
  "pages": [
    ["lab-setup.html", "Lab setup"],
    ["glossary.html", "Glossary"],
    ["cost.html", "Cost"],
    ["exam-map.html", "Exam map"]
  ]
}

const UNITS = [
  {"tier":"Tier 0: Foundations"},
  {"n":1,"dir":"unit-01-why-iac","title":"Why infrastructure as code","desc":"Declarative infrastructure, what Terraform does and doesn't do, the alternatives. Start the project repo and its first decision record.","ready":true},
  {"n":2,"dir":"unit-02-aws-account","title":"An AWS account, done safely","desc":"Root user, MFA, IAM Identity Center, short-lived CLI credentials, regions, and a budget alarm before anything else.","ready":true},
  {"tier":"Tier 1: Terraform core"},
  {"n":3,"dir":"unit-03-core-loop","title":"The core loop","desc":"Providers, resources, init, plan, apply, destroy. The dependency graph and the lock file. A container registry as the first resource.","ready":true},
  {"n":4,"dir":"unit-04-language","title":"The language","desc":"Variables with validation, outputs, locals, data sources, expressions, for_each and count, terraform console.","ready":true},
  {"n":5,"dir":"unit-05-state","title":"State","desc":"What state holds and why it's dangerous. A state bucket with locking, migration, import, moved and removed, drift.","ready":true},
  {"tier":"Tier 2: Building the service"},
  {"n":6,"dir":"unit-06-networking","title":"Networking as code","desc":"VPC, subnets across zones, route tables, an internet gateway, security groups. Why there's no NAT gateway.","ready":true},
  {"n":7,"dir":"unit-07-deploy-service","title":"Deploy the service","desc":"A Go service on ECS Fargate behind a load balancer: image, task definition, IAM roles, health checks, logs, rollbacks.","ready":true},
  {"n":8,"dir":"unit-08-modules","title":"Modules","desc":"Extract network and service modules without destroying anything, module contracts, registry modules, versioning, terraform test.","ready":true},
  {"n":9,"dir":"unit-09-environments","title":"Environments","desc":"Dev and prod as directories, not workspaces. A shared registry, build once and promote, thin environment roots.","ready":true},
  {"tier":"Tier 3: Delivery and reliability"},
  {"n":10,"dir":"unit-10-ci-oidc","title":"CI/CD with OIDC","desc":"GitHub Actions: checks and plans on pull requests, apply on merge, prod approval, nightly teardown. AWS access with no stored keys.","ready":true},
  {"n":11,"dir":"unit-11-slo-alerting","title":"SLOs and alerting","desc":"An availability SLO, error budgets, multiwindow burn-rate alerts, a dashboard and a runbook, all in Terraform. Then a game day.","ready":true},
  {"tier":"Tier 4: Production-ready"},
  {"n":12,"dir":"unit-12-hardening","title":"Hardening and wrap-up","desc":"Least-privilege deploy roles, permissions boundaries, write-only secrets, checkov, gitleaks, pinned actions, cost review, the final README.","ready":true},
]
