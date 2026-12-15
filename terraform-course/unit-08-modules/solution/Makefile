# Run `make help` for the list. ENV picks the environment folder (default dev).
ENV    ?= dev
REGION ?= ap-southeast-1
TF     := terraform -chdir=envs/$(ENV)
# Every image is tagged with the commit it was built from. Tags are immutable in ECR.
TAG    ?= $(shell git rev-parse --short=12 HEAD)
export TF_VAR_image_tag := $(TAG)

.PHONY: help init registry image up down url check test
help:
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-10s %s\n", $$1, $$2}'

init: ## terraform init with the S3 backend (needs backend.hcl in the env folder)
	$(TF) init -backend-config=backend.hcl

# The registry has to exist before an image can be pushed, and the service needs
# the image. Creating the registry first with -target breaks that loop. Unit 9
# moves the registry out of this folder, and this step goes away.
registry: ## Create only the image registry
	$(TF) apply -target=aws_ecr_repository.app -target=aws_ecr_lifecycle_policy.keep_recent

image: ## Build and push the image for the current commit
	@git diff --quiet HEAD -- app || echo "warning: app/ has uncommitted changes; the image will not match commit $(TAG)"
	@REPO=$$($(TF) output -raw ecr_repository_url) && \
	if aws ecr describe-images --region $(REGION) --repository-name "$${REPO#*/}" --image-ids imageTag=$(TAG) >/dev/null 2>&1; then \
		echo "image $(TAG) is already in ECR"; \
	else \
		aws ecr get-login-password --region $(REGION) | docker login --username AWS --password-stdin "$${REPO%%/*}" && \
		docker build --platform linux/arm64 -t "$$REPO:$(TAG)" app && \
		docker push "$$REPO:$(TAG)"; \
	fi

up: registry image ## Create everything and deploy the current commit
	$(TF) apply

down: ## Destroy everything in the environment
	$(TF) destroy

url: ## Print the service URL
	@$(TF) output -raw service_url; echo

check: ## Format check and validate every Terraform folder
	terraform fmt -check -recursive
	@for d in bootstrap envs/*; do terraform -chdir=$$d validate || exit 1; done

test: ## Go unit tests
	cd app && go test ./...
