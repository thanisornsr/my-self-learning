# Run `make help` for the list. ENV picks the environment folder: dev (default) or prod.
#   make up               build and push the image, then create or update dev
#   make up ENV=prod      deploy the same image to prod
#   make up FAIL_RATE=0.2 game day: fail 20% of requests (set it back to 0 after)
ENV    ?= dev
REGION ?= ap-southeast-1
TF     := terraform -chdir=envs/$(ENV)
# Every image is tagged with the commit it was built from. Tags are immutable in ECR.
TAG    ?= $(shell git rev-parse --short=12 HEAD)
export TF_VAR_image_tag := $(TAG)
# Game-day faults. Unset means 0, so a plain `make up` always removes them.
export TF_VAR_fail_rate := $(or $(FAIL_RATE),0)
export TF_VAR_extra_latency_ms := $(or $(LATENCY_MS),0)
# Requests per second for `make traffic`.
RPS    ?= 5

.PHONY: help init image up down url check test traffic
help:
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-10s %s\n", $$1, $$2}'

init: ## terraform init with the S3 backend (needs backend.hcl in the env folder)
	$(TF) init -backend-config=backend.hcl

image: ## Build and push the image for the current commit (skipped if already pushed)
	@git diff --quiet HEAD -- app || echo "warning: app/ has uncommitted changes; the image will not match commit $(TAG)"
	@REPO=$$(terraform -chdir=bootstrap output -raw ecr_repository_url) && \
	if aws ecr describe-images --region $(REGION) --repository-name "$${REPO#*/}" --image-ids imageTag=$(TAG) >/dev/null 2>&1; then \
		echo "image $(TAG) is already in ECR"; \
	else \
		aws ecr get-login-password --region $(REGION) | docker login --username AWS --password-stdin "$${REPO%%/*}" && \
		docker build --platform linux/arm64 -t "$$REPO:$(TAG)" app && \
		docker push "$$REPO:$(TAG)"; \
	fi

up: image ## Create or update the environment with the current commit's image
	$(TF) apply

down: ## Destroy everything in the environment (the registry and state bucket stay)
	$(TF) destroy

url: ## Print the service URL
	@$(TF) output -raw service_url; echo

check: ## Format check and validate every Terraform folder
	terraform fmt -check -recursive
	@for d in bootstrap envs/*; do terraform -chdir=$$d validate || exit 1; done

test: ## Go unit tests and Terraform module tests
	cd app && go test ./...
	@for m in modules/*; do terraform -chdir=$$m init -backend=false -input=false >/dev/null && terraform -chdir=$$m test || exit 1; done

traffic: ## Send RPS requests per second to the service until Ctrl-C (game days)
	scripts/traffic.sh "$$($(TF) output -raw service_url)" $(RPS)
