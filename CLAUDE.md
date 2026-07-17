# CLAUDE.md — k8s-gitops-platform

Team-shared repository instructions. Commit to git. Keep under 200 lines.

## 1. Repository Purpose

- This repository contains the Kubernetes desired state for the platform.
- The cluster is reconciled by ArgoCD (pull-based GitOps). Never push changes directly to the cluster.
- Prefer repository changes over direct cluster changes. `kubectl apply` by hand is an incident, not a workflow.

## 2. Repository Map

- Helm charts: `charts/` (application charts, e.g. `charts/demo-app`)
- Environment values: `envs/dev/`, `envs/staging/`, `envs/production/` (per-env Helm values)
- Cluster configuration: `clusters/kind/` (ArgoCD bootstrap + app-of-apps definitions)
- Infrastructure: `terraform/` (kind cluster provisioning)
- Bootstrap automation: `ansible/` (ArgoCD, Kyverno, sealed-secrets, monitoring install)
- Admission policies: `policies/kyverno/`
- CI: `.github/workflows/` (validation only — CD is ArgoCD's job)
- Runbook and docs: `docs/`
- Helper scripts: `scripts/`, `Makefile`

## 3. Environment Safety

- Confirm the target environment before planning any change.
- Confirm cluster context and namespace before any cluster read: `kubectl config current-context`.
- Expected local context is `kind-gitops-platform`. Never assume the current kubectl context is correct.
- Treat `envs/production/` and `clusters/` as read-only unless approval is explicit.
- Never run destructive commands (`kubectl delete`, `terraform destroy`) without explicit user confirmation in the same session.

## 4. Kubernetes Conventions

- Use immutable image references. Tags are pinned (e.g. `1.27.1`); never `latest`.
- Every workload declares resource requests and limits.
- Preserve existing labels, selectors, naming, and ownership annotations.
- Follow existing probe patterns (liveness + readiness on every Deployment).
- Follow existing securityContext patterns (runAsNonRoot, drop ALL capabilities, readOnlyRootFilesystem).
- Never invent API versions, fields, CRDs, or annotations. Verify against `kubectl explain` or upstream docs.
- All namespaces are declared in git, labeled with `app.kubernetes.io/managed-by: argocd`.

## 5. Security Boundaries

- Never print, decode, or commit Secret values. Secrets enter the cluster via sealed-secrets only.
- Never expose kubeconfig, tokens, certificates, or private keys in output, logs, or commits.
- Do not broaden RBAC without evidence of need and explicit approval.
- Do not disable Kyverno policies, probes, or security controls to make something "work".
- Trivy/Checkov findings rated HIGH or CRITICAL block merge; do not suppress without a documented waiver in the PR.

## 6. Change Workflow

1. Read the nearest CLAUDE.md and matching `.claude/rules/*.md` for the files you touch.
2. State assumptions and missing context before editing.
3. Produce a plan before editing: files, risk, blast radius, validation steps.
4. Make the smallest repository-scoped change that achieves the goal.
5. Render (`helm template`), validate, and review the diff.
6. Open a pull request. Deployment happens only via ArgoCD reconciliation after merge.

## 7. Validation Commands

- `helm lint ./charts/demo-app`
- `helm template demo-app ./charts/demo-app -f envs/dev/values.yaml`
- `helm template demo-app ./charts/demo-app -f envs/<env>/values.yaml | kubeconform -strict -summary -ignore-missing-schemas`
- `kubectl diff -f <rendered-manifest>` (against the confirmed context only)
- `kubectl config current-context`
- `make validate` (runs the full local validation suite, mirrors CI)
- `act -j validate` (run the GitHub Actions CI job locally in WSL)

## 8. Production Restrictions

- Do not apply directly to production. Production changes flow: PR -> review -> merge -> ArgoCD sync.
- Do not delete namespaces, workloads, PVCs, or finalizers.
- Do not restart, scale, or roll back production without approval.
- Production ArgoCD apps use manual sync (no auto-sync); a human clicks sync after merge.
- Stop when the request exceeds the approved scope and report back.

## 9. Required Output

For every change, report:
- Files inspected
- Assumptions made and evidence still missing
- Proposed change and blast radius
- Validation results (lint, render, kubeconform, policy check)
- Remaining risks and the rollback path (git revert + ArgoCD sync)

## 10. Definition of Done

- Repository conventions are preserved.
- Rendered manifests are valid (`helm template` succeeds, kubeconform passes).
- The diff contains only intended changes.
- Kyverno policies still pass (`kyverno apply policies/kyverno/ --resource <rendered>`).
- Security and ownership controls remain intact.
- Deployment follows the approved GitOps path: merge to main, ArgoCD reconciles.

---
CLAUDE.md provides context, not guaranteed enforcement. Enforcement lives in
CI gates (`.github/workflows/ci.yaml`), Kyverno admission policies, and branch protection.
