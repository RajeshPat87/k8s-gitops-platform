SHELL := /bin/bash
CLUSTER := gitops-platform
KUBECONFIG_PATH := $(HOME)/.kube/kind-$(CLUSTER).config
ENVS := dev staging production

.PHONY: help up bootstrap down validate lint render kubeconform policy security ci argocd-password argocd-ui status

help: ## Show targets
	@grep -E '^[a-zA-Z_-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  \033[36m%-18s\033[0m %s\n", $$1, $$2}'

up: ## Create kind cluster via Terraform
	cd terraform && terraform init && terraform apply -auto-approve
	@echo "export KUBECONFIG=$(KUBECONFIG_PATH)"

bootstrap: ## Install ArgoCD + DevSecOps stack via Ansible
	cd ansible && ansible-galaxy collection install -r requirements.yml && \
	KUBECONFIG=$(KUBECONFIG_PATH) ansible-playbook playbooks/bootstrap.yml

down: ## Destroy kind cluster
	cd terraform && terraform destroy -auto-approve

lint: ## Helm lint
	helm lint ./charts/demo-app

render: ## Render all environments
	@for e in $(ENVS); do \
	  echo "=== $$e ==="; \
	  helm template demo ./charts/demo-app -f envs/$$e/values.yaml > /tmp/rendered-$$e.yaml; \
	  echo "wrote /tmp/rendered-$$e.yaml"; \
	done

kubeconform: render ## Schema-validate rendered manifests
	@for e in $(ENVS); do \
	  echo "=== kubeconform $$e ==="; \
	  kubeconform -strict -summary -ignore-missing-schemas /tmp/rendered-$$e.yaml; \
	done

policy: render ## Kyverno policy check against rendered manifests
	@for e in $(ENVS); do \
	  echo "=== kyverno $$e ==="; \
	  kyverno apply policies/kyverno/ --resource /tmp/rendered-$$e.yaml; \
	done

security: ## Trivy config scan + gitleaks (local)
	trivy config --severity HIGH,CRITICAL --exit-code 1 .
	-gitleaks detect --source . -v

tf-validate: ## Terraform fmt + validate
	cd terraform && terraform fmt -check -recursive && terraform init -backend=false && terraform validate

validate: lint kubeconform policy tf-validate ## Full local validation suite (mirrors CI)
	@echo "All validation passed."

ci: ## Run the actual GitHub Actions workflow locally with act (WSL)
	act -j validate
	act -j terraform

argocd-password: ## Print ArgoCD initial admin password
	KUBECONFIG=$(KUBECONFIG_PATH) kubectl -n argocd get secret argocd-initial-admin-secret \
	  -o jsonpath='{.data.password}' | base64 -d; echo

argocd-ui: ## Port-forward ArgoCD UI to https://localhost:8081
	KUBECONFIG=$(KUBECONFIG_PATH) kubectl -n argocd port-forward svc/argocd-server 8081:443

status: ## Show ArgoCD apps and demo namespaces
	KUBECONFIG=$(KUBECONFIG_PATH) kubectl -n argocd get applications
	KUBECONFIG=$(KUBECONFIG_PATH) kubectl get pods -A | grep -E 'demo-|argocd|kyverno' || true
