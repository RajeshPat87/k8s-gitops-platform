# RUNBOOK — WSL (Ubuntu) Local Setup and Manual CI/CD

Target: Windows 11 + WSL2 Ubuntu, Docker Desktop with WSL integration enabled.

## 0. Prerequisites (one-time)

```bash
# Base tooling
sudo apt update && sudo apt install -y curl unzip make python3-pip pipx git

# Docker: verify WSL integration (Docker Desktop > Settings > Resources > WSL Integration)
docker version

# kind
curl -Lo ./kind https://kind.sigs.k8s.io/dl/v0.24.0/kind-linux-amd64
chmod +x kind && sudo mv kind /usr/local/bin/

# kubectl
curl -LO "https://dl.k8s.io/release/$(curl -Ls https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
chmod +x kubectl && sudo mv kubectl /usr/local/bin/

# Terraform
curl -fsSL https://releases.hashicorp.com/terraform/1.9.8/terraform_1.9.8_linux_amd64.zip -o tf.zip
unzip tf.zip && sudo mv terraform /usr/local/bin/ && rm tf.zip

# Helm
curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash

# Ansible + kubernetes collection deps
pipx install ansible-core
pipx inject ansible-core kubernetes
ansible-galaxy collection install kubernetes.core

# kubeconform (schema validation)
curl -sL https://github.com/yannh/kubeconform/releases/download/v0.6.7/kubeconform-linux-amd64.tar.gz | tar xz
sudo mv kubeconform /usr/local/bin/

# Kyverno CLI (policy testing without a cluster)
curl -sL https://github.com/kyverno/kyverno/releases/download/v1.13.2/kyverno-cli_v1.13.2_linux_x86_64.tar.gz | tar xz
sudo mv kyverno /usr/local/bin/

# Trivy (misconfig + vuln scanning)
curl -sfL https://raw.githubusercontent.com/aquasecurity/trivy/main/contrib/install.sh | sudo sh -s -- -b /usr/local/bin

# gitleaks (secret scanning)
curl -sL https://github.com/gitleaks/gitleaks/releases/download/v8.21.2/gitleaks_8.21.2_linux_x64.tar.gz | tar xz gitleaks
sudo mv gitleaks /usr/local/bin/

# act — run GitHub Actions locally (manual CI in WSL)
curl -sL https://raw.githubusercontent.com/nektos/act/master/install.sh | sudo bash -s -- -b /usr/local/bin

# argocd CLI
curl -sSL -o argocd https://github.com/argoproj/argo-cd/releases/latest/download/argocd-linux-amd64
chmod +x argocd && sudo mv argocd /usr/local/bin/
```

## 1. Provision the kind cluster (Terraform)

```bash
make up
# equivalent to: cd terraform && terraform init && terraform apply -auto-approve

export KUBECONFIG=$HOME/.kube/kind-gitops-platform.config
kubectl config current-context   # must print: kind-gitops-platform
kubectl get nodes                # 1 control-plane + 2 workers
```

## 2. Bootstrap the platform (Ansible)

Installs ingress-nginx, Kyverno, sealed-secrets, kube-prometheus-stack, ArgoCD,
applies Kyverno policies, then applies the single root app (app-of-apps).
After this, git is the source of truth — Ansible never touches apps again.

```bash
# First: update gitops_repo_url in ansible/group_vars_all.yml and
# repoURL in clusters/kind/**/*.yaml to YOUR GitHub repo, then push to main.

make bootstrap
```

## 3. Access ArgoCD

```bash
make argocd-password        # prints admin password
make argocd-ui              # port-forward https://localhost:8081  (user: admin)

# or via CLI:
argocd login localhost:8081 --username admin --password '<from above>' --insecure
argocd app list
```

Expected apps: `root`, `demo-app-dev` (auto-sync), `demo-app-staging` (auto-sync),
`demo-app-production` (manual sync — Missing/OutOfSync until a human syncs it).

## 4. The GitOps flow (no push-based pipeline)

1. Branch, edit (e.g. bump `image.tag` in `envs/dev/values.yaml`).
2. `make validate` locally.
3. Push branch, open PR. GitHub Actions runs validation + security gates only.
4. Merge to main. **CI does not deploy anything.**
5. ArgoCD detects the new commit (polls ~3 min, or `argocd app sync demo-app-dev` to force):
   - dev/staging reconcile automatically (prune + self-heal)
   - production waits for manual sync: `argocd app sync demo-app-production`
6. Verify: `make status` and `curl -H "Host: demo-dev.localtest.me" http://localhost:8080`

Rollback = `git revert <commit>` + merge; ArgoCD reconciles back. Never `kubectl rollout undo`.

## 5. Manual CI runs

### 5a. Full local mirror (fastest, no Docker overhead)

```bash
make validate      # helm lint + render + kubeconform + kyverno + terraform validate
make security      # trivy config scan + gitleaks
```

### 5b. Run the real GitHub Actions workflow locally with act

```bash
# from repo root; act uses Docker to replicate ubuntu-latest
act -l                          # list jobs
act -j validate                 # run the validate job
act -j terraform                # run the terraform job
act workflow_dispatch           # simulate a manual dispatch of the whole workflow
```

First run: pick the `medium` image when act asks. If tool downloads fail inside
act containers, prefer `make validate` — it is the same logic.

### 5c. Manual dispatch on GitHub (real runners)

```bash
gh workflow run ci.yaml --ref main
gh run watch
```

(`workflow_dispatch` is already enabled in `.github/workflows/ci.yaml`.)

## 6. Teardown

```bash
make down          # terraform destroy — removes the kind cluster entirely
```

## 7. Troubleshooting (WSL-specific)

- `kind` fails to create: Docker Desktop WSL integration off, or WSL memory too low.
  Add to `%UserProfile%\.wslconfig`: `[wsl2]` / `memory=8GB`, then `wsl --shutdown`.
- Ports 8080/8443 busy on Windows host: change `host_port` in `terraform/main.tf`.
- ArgoCD app stuck `Unknown`: repo URL wrong or repo private — add repo creds:
  `argocd repo add https://github.com/<you>/<repo>.git --username <you> --password <PAT>`.
- Kyverno blocking a pod: `kubectl get events -n demo-dev --sort-by=.lastTimestamp`
  shows the policy message; fix the manifest in git, don't relax the policy.
- Clock drift after Windows sleep breaks TLS: `sudo hwclock -s`.
