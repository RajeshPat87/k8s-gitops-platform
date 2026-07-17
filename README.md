# k8s-gitops-platform

Pull-based GitOps platform on kind, following the CLAUDE.md repository blueprint
(context, conventions, validation commands, safety boundaries, definition of done).

## Architecture

```
 Developer PR ──> GitHub Actions (validate + DevSecOps gates ONLY)
      │                      no deploy step
      ▼
   merge to main  ◄──────────── git = source of truth
      │
      ▼  (pull)
   ArgoCD (in-cluster) reconciles:
      ├── demo-app-dev         auto-sync + prune + self-heal
      ├── demo-app-staging     auto-sync + prune + self-heal
      └── demo-app-production  MANUAL sync (human approval)

 Cluster:   kind (Terraform, tehcyx/kind provider)
 Bootstrap: Ansible (ingress-nginx, Kyverno, sealed-secrets,
            kube-prometheus-stack, ArgoCD, root app-of-apps)
 Policy:    Kyverno admission control (no :latest, requests/limits,
            runAsNonRoot, probes)
 Security:  Trivy, Checkov, Gitleaks, kubeconform, Kyverno CLI in CI
```

## Layout

| Path | Purpose |
|---|---|
| `CLAUDE.md` | Repo instructions for Claude Code (context, not enforcement) |
| `.claude/rules/` | Scoped rules loaded per matching file paths |
| `terraform/` | kind cluster provisioning |
| `ansible/` | One-shot platform bootstrap |
| `charts/demo-app/` | Application Helm chart |
| `envs/{dev,staging,production}/` | Per-environment Helm values |
| `clusters/kind/` | ArgoCD app-of-apps + Applications |
| `policies/kyverno/` | Admission policies (enforcement layer) |
| `.github/workflows/ci.yaml` | Validation + security CI (no CD) |
| `docs/RUNBOOK.md` | WSL setup + manual CI/CD runs |
| `Makefile` | Local mirror of CI (`make validate`, `make ci`) |

## Quick start (WSL)

```bash
make up          # Terraform: create kind cluster
make bootstrap   # Ansible: install stack + hand over to ArgoCD
make validate    # local CI mirror
make ci          # run real GitHub Actions locally via act
```

Full instructions: [docs/RUNBOOK.md](docs/RUNBOOK.md)
