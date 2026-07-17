---
paths:
  - "charts/**/*.{yaml,yml,tpl}"
---
# Helm Rules
- Render before recommending changes: `helm template demo-app ./charts/demo-app -f envs/dev/values.yaml`.
- Preserve helper (`_helpers.tpl`) and values conventions; do not rename existing values keys.
- Check selectors and immutable fields (Deployment `spec.selector` is immutable — changing it forces a recreate).
- Report the values files used for every render.
- Any new template must include resources, probes, and securityContext blocks.
