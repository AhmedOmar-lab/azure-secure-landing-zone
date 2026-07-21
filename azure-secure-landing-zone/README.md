# Secure Azure Landing Zone

A reusable Terraform module for a security-baseline Azure environment — segmented networking, least-privilege RBAC, an RBAC-authorized Key Vault, and centralized logging — plus a drift checker that flags when the live environment stops matching what Terraform says it should be.

This is the kind of foundational setup that has to exist before any workload gets deployed into an Azure subscription. The goal isn't to spin up as many resources as possible — it's to make the *secure* configuration the *default* one, so nobody has to remember to lock things down after the fact.

## Architecture

```mermaid
flowchart TB
    subgraph RG["Resource Group: rg-landingzone-dev"]
        subgraph VNET["VNet 10.20.0.0/16"]
            APP["app subnet\n10.20.1.0/24\nNSG: allow 443 in, deny rest"]
            DATA["data subnet\n10.20.2.0/24\nNSG: allow from app only"]
            MGMT["management subnet\n10.20.3.0/24\nNSG: allow from jumpbox range only"]
        end
        KV["Key Vault\nRBAC-authorized, purge protection on,\nnetwork default: Deny"]
        LAW["Log Analytics Workspace\ncentral logs: NSG events, VNet metrics, Key Vault audit"]
        ROLE["Custom Role: Landing Zone Operator\ncan manage compute/network/storage,\ncannot touch RBAC or delete the RG"]
    end

    APP -->|allowed traffic| DATA
    APP --> KV
    APP -.diagnostic logs.-> LAW
    DATA -.diagnostic logs.-> LAW
    MGMT -.diagnostic logs.-> LAW
    KV -.audit logs.-> LAW
    ROLE -->|scoped to| RG
```

## Design decisions (and why)

**Three subnets, three NSGs, deny-by-default.** The `data` subnet has no path in from the internet at all — only the `app` subnet can reach it, and only on the port it actually needs. This is the single biggest thing that limits blast radius if the app tier is compromised: an attacker who lands in `app` still can't reach `data` on anything but SQL, and can't reach `management` at all.

**A custom RBAC role instead of Contributor.** It's common to hand out `Contributor` because it's fast. `Contributor` can also modify NSG rules, which means anyone with that role can quietly undo the network segmentation above. The `Landing Zone Operator` role explicitly excludes `Microsoft.Authorization/*` and Key Vault access-policy writes, so operational access doesn't imply security-control access.

**Key Vault: RBAC-authorized, purge protection on, network default Deny.** Access-policy-based Key Vaults are easy to misconfigure incrementally over time (one-off access grants that never get cleaned up). RBAC authorization keeps vault access consistent with the same role assignments used everywhere else. Purge protection means a compromised or careless delete can't destroy secrets permanently — soft-delete alone doesn't guarantee that.

**Everything logs to one place.** NSG allow/deny events, VNet metrics, and Key Vault audit events all flow into a single Log Analytics workspace. Segmented networking is only useful if someone can actually see when a rule gets hit or a vault gets accessed.

## Repo structure

```
terraform/
  main.tf                  # wires the modules together
  variables.tf / outputs.tf
  terraform.tfvars.example
  modules/
    networking/             # VNet, subnets, NSGs
    identity/                # custom RBAC role + assignments
    keyvault/                 # RBAC-authorized Key Vault
    monitoring/                # Log Analytics + diagnostic settings
drift-checker/
  check_drift.py            # compares live Azure state to the Terraform baseline
  sample_data/
    expected_config.json     # what Terraform says should exist
    live_state.json           # a simulated "actual" state, with realistic drift
    drift_report.md            # generated report from the sample run
```

## Deploying

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars   # fill in real object IDs
terraform init
terraform plan
terraform apply
```

## Drift checker

Terraform tells you what *should* be deployed. It doesn't tell you when someone opens a port manually in the portal at 2am to debug something and forgets to close it again. That's what this script is for.

```bash
cd drift-checker
pip install -r requirements.txt
python check_drift.py --expected sample_data/expected_config.json --live sample_data/live_state.json --output drift_report
```

In this repo, `live_state.json` is a stand-in for a real Azure export — in production, `load_json(args.live)` would be replaced with calls to the Azure SDK (`azure-mgmt-network`, `azure-mgmt-authorization`, `azure-mgmt-keyvault`) to pull the actual current state of the subscription.

### Sample run

The included sample data simulates three realistic incidents: a debug NSG rule left open to `0.0.0.0/0` on the data subnet, an external contractor granted `Owner` outside of Terraform, and a Key Vault that drifted from RBAC authorization with network access left open.

```
Drift findings: 5
  [Critical] nsg-data-dev — Unmanaged NSG rule added outside Terraform
  [High] nsg-management-dev — Unmanaged NSG rule added outside Terraform
  [Critical] rg-landingzone-dev — Unmanaged role assignment
  [High] kv-lz-dev — Key Vault configuration drift
  [Critical] kv-lz-dev — Key Vault configuration drift
```

![Drift findings by severity](drift-checker/sample_data/drift_report_severity_chart.png)

![Drift findings by resource](drift-checker/sample_data/drift_report_resource_chart.png)

Full findings table: [`drift-checker/sample_data/drift_report.md`](drift-checker/sample_data/drift_report.md)

## Why I built this

My day-to-day work is in Azure identity and access — Entra ID, RBAC, Conditional Access — plus scoping Azure migrations for customer workloads. This project ties those together into the layer that sits underneath both: the network and identity baseline a workload lands on, and a way to catch when that baseline quietly stops matching what was intended.

---
Built by [Ahmed Omar](https://linkedin.com/in/ahmed-omar-9b6b36222) — Cloud Infrastructure Engineer, Microsoft
