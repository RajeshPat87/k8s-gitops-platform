---
paths:
  - "terraform/**/*.tf"
---
# Terraform Rules
- Always run `terraform fmt -check` and `terraform validate` before proposing changes.
- Show `terraform plan` output before any apply.
- Never run `terraform destroy` without explicit confirmation in the same session.
- Pin provider versions; do not loosen version constraints.
