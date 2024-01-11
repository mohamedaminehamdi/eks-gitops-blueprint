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

