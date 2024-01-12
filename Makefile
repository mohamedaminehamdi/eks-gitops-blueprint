ENV          ?= dev
TF_DIR       := terraform/envs/$(ENV)
KUBE_VERSION ?= 1.30.0
OVERLAYS     := $(wildcard gitops/apps/*/overlays/*)

# Upstream Kubernetes schemas plus the community catalog for CRDs (Argo CD, cert-manager, ESO).
CRD_SCHEMAS := https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json
KUBECONFORM := kubeconform -strict -summary -kubernetes-version $(KUBE_VERSION) \
	-schema-location default -schema-location '$(CRD_SCHEMAS)'

.DEFAULT_GOAL := help
.PHONY: help fmt fmt-check validate tflint k8s-validate check init plan apply kubeconfig destroy clean

help: ## List targets
	@grep -E '^[a-z0-9-]+:.*## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*## "}; {printf "  %-13s %s\n", $$1, $$2}'

## --- Static checks (what CI runs) -------------------------------------------

fmt: ## Format all Terraform files
	terraform fmt -recursive

fmt-check: ## Fail if any Terraform file is not formatted
	terraform fmt -check -recursive

validate: ## terraform init -backend=false && validate, for every env
	@for env in terraform/envs/*/; do \
		echo "==> $$env"; \
		terraform -chdir=$$env init -backend=false -input=false >/dev/null && \
		terraform -chdir=$$env validate || exit 1; \
	done

tflint: ## Lint the envs and the local modules they call
	tflint --init --config $(CURDIR)/.tflint.hcl
	tflint --recursive --config $(CURDIR)/.tflint.hcl --format compact

k8s-validate: ## Render overlays and the bootstrap chart, validate everything with kubeconform
	@for overlay in $(OVERLAYS); do \
		echo "==> $$overlay"; \
		kubectl kustomize $$overlay | $(KUBECONFORM) - || exit 1; \
	done
	@echo "==> gitops/platform" && $(KUBECONFORM) gitops/platform
	@echo "==> gitops/bootstrap" && helm template bootstrap gitops/bootstrap --namespace argocd | $(KUBECONFORM) -

check: fmt-check validate tflint k8s-validate ## Run all static checks

## --- Lifecycle (ENV=dev|prod) -----------------------------------------------

init: ## Init the S3 backend: make init ENV=dev TF_STATE_BUCKET=... AWS_REGION=...
	$(if $(TF_STATE_BUCKET),,$(error TF_STATE_BUCKET is required))
	$(if $(AWS_REGION),,$(error AWS_REGION is required))
	terraform -chdir=$(TF_DIR) init -backend-config="bucket=$(TF_STATE_BUCKET)" -backend-config="region=$(AWS_REGION)"

plan: ## Plan ENV into a plan file
	terraform -chdir=$(TF_DIR) plan -out=tfplan

apply: ## Apply the plan file written by `make plan`
	terraform -chdir=$(TF_DIR) apply tfplan

kubeconfig: ## Point kubectl at the ENV cluster
	eval "$$(terraform -chdir=$(TF_DIR) output -raw configure_kubectl)"

destroy: ## Delete Argo CD apps first (releases AWS load balancers), then destroy ENV
	-kubectl -n argocd delete application root --timeout=10m
	terraform -chdir=$(TF_DIR) destroy

clean: ## Remove local Terraform caches and plan files (keeps lock files)
	find terraform -type d -name .terraform -prune -exec rm -rf {} +
	find terraform -name tfplan -delete
