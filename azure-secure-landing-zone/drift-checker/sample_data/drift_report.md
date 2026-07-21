# Landing Zone Drift Report

**Findings:** 5 (3 critical, 2 high, 0 medium, 0 low)

| Severity | Resource | Issue | Detail |
|---|---|---|---|
| Critical | nsg-data-dev | Unmanaged NSG rule added outside Terraform | Rule 'TempDebugAccess' allows 0.0.0.0/0 on port 1433 — not defined in Terraform config |
| Critical | rg-landingzone-dev | Unmanaged role assignment | 'external-contractor@vendor.com' has been granted 'Owner' outside of Terraform |
| Critical | kv-lz-dev | Key Vault configuration drift | Key Vault network default action no longer denies by default (expected 'Deny', found 'Allow') |
| High | nsg-management-dev | Unmanaged NSG rule added outside Terraform | Rule 'AllowRDPFromHomeIP' allows 203.0.113.44/32 on port 3389 — not defined in Terraform config |
| High | kv-lz-dev | Key Vault configuration drift | Key Vault has drifted from RBAC to access-policy authorization (expected True, found False) |