---
paths:
  - "envs/production/**/*.{yaml,yml}"
  - "clusters/**/*.{yaml,yml}"
---
# Production Rules
- Work read-only until approval is explicit.
- Show the complete diff and blast radius before proposing a change.
- Do not weaken availability (replicas, PDB, HPA minReplicas) or security controls.
- Route all changes through pull request and GitOps. Never suggest `kubectl apply` here.
- Production ArgoCD Applications must keep `syncPolicy` manual. Never add auto-sync to production.
