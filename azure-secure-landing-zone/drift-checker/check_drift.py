#!/usr/bin/env python3
"""
Landing Zone Drift Checker
---------------------------
Compares the Terraform-defined baseline for a landing zone (NSG rules,
role assignments, Key Vault settings) against the actual deployed state,
and flags security-relevant drift: rules opened wider than intended,
role assignments that didn't come from Terraform, and Key Vault settings
that have been loosened.

In a real environment, "live state" would come from the Azure SDK
(azure-mgmt-network, azure-mgmt-authorization, azure-mgmt-keyvault) or
`az` CLI JSON output. Here it's read from a JSON file so the tool can be
demonstrated without live Azure credentials — swap load_live_state() for
an Azure SDK call to run it against a real subscription.

Usage:
    python check_drift.py --expected sample_data/expected_config.json \
                           --live sample_data/live_state.json \
                           --output drift_report
"""

import argparse
import json
from collections import Counter
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

SEVERITY_COLORS = {
    "Critical": "#E5484D",
    "High": "#F2A93B",
    "Medium": "#4FC3E8",
    "Low": "#6EE7A8",
}
SEVERITY_ORDER = ["Critical", "High", "Medium", "Low"]

OPEN_SOURCES = {"0.0.0.0/0", "*", "Internet"}


def parse_args():
    p = argparse.ArgumentParser(description="Detect drift between Terraform-defined and live Azure landing zone config.")
    p.add_argument("--expected", required=True, help="Path to expected_config.json (Terraform baseline)")
    p.add_argument("--live", required=True, help="Path to live_state.json (actual deployed state)")
    p.add_argument("--output", default="drift_report", help="Output file prefix")
    return p.parse_args()


def load_json(path):
    return json.loads(Path(path).read_text(encoding="utf-8"))


def check_nsg_drift(expected, live):
    findings = []
    for nsg_name, expected_rules in expected["nsg_rules"].items():
        live_rules = live["nsg_rules"].get(nsg_name, [])
        expected_names = {r["name"] for r in expected_rules}
        live_names = {r["name"] for r in live_rules}

        # Unexpected rules added outside Terraform
        for rule in live_rules:
            if rule["name"] not in expected_names:
                is_wide_open = rule["access"] == "Allow" and rule["source"] in OPEN_SOURCES
                findings.append({
                    "resource": nsg_name,
                    "issue": "Unmanaged NSG rule added outside Terraform",
                    "detail": f"Rule '{rule['name']}' allows {rule['source']} on port {rule['port']} — not defined in Terraform config",
                    "severity": "Critical" if is_wide_open else "High",
                })

        # Rules Terraform expects that are missing live (config drift the other way)
        for rule in expected_rules:
            if rule["name"] not in live_names:
                findings.append({
                    "resource": nsg_name,
                    "issue": "Expected NSG rule missing from live state",
                    "detail": f"Rule '{rule['name']}' is defined in Terraform but not present in the live NSG",
                    "severity": "Medium",
                })
    return findings


def check_role_drift(expected, live):
    findings = []
    expected_set = {(r["principal"], r["role"], r["scope"]) for r in expected["role_assignments"]}
    live_set = {(r["principal"], r["role"], r["scope"]) for r in live["role_assignments"]}

    for principal, role, scope in live_set - expected_set:
        severity = "Critical" if role in ("Owner", "Contributor") else "High"
        findings.append({
            "resource": scope,
            "issue": "Unmanaged role assignment",
            "detail": f"'{principal}' has been granted '{role}' outside of Terraform",
            "severity": severity,
        })

    for principal, role, scope in expected_set - live_set:
        findings.append({
            "resource": scope,
            "issue": "Expected role assignment missing",
            "detail": f"'{principal}' should have '{role}' per Terraform but does not currently",
            "severity": "Medium",
        })
    return findings


def check_keyvault_drift(expected, live):
    findings = []
    exp_kv = expected["key_vault"]
    live_kv = live["key_vault"]
    name = live_kv.get("name", "key-vault")

    checks = [
        ("purge_protection_enabled", "Critical", "Purge protection has been disabled"),
        ("rbac_authorization", "High", "Key Vault has drifted from RBAC to access-policy authorization"),
        ("network_default_action", "Critical", "Key Vault network default action no longer denies by default"),
    ]

    for field, severity, message in checks:
        if exp_kv.get(field) != live_kv.get(field):
            findings.append({
                "resource": name,
                "issue": "Key Vault configuration drift",
                "detail": f"{message} (expected {exp_kv.get(field)!r}, found {live_kv.get(field)!r})",
                "severity": severity,
            })
    return findings


def evaluate(expected, live):
    findings = []
    findings += check_nsg_drift(expected, live)
    findings += check_role_drift(expected, live)
    findings += check_keyvault_drift(expected, live)
    return findings


def _style_axes(ax):
    ax.set_facecolor("#111927")
    ax.figure.set_facecolor("#0A0F1A")
    ax.tick_params(colors="#8A97AC", labelsize=9)
    for spine in ax.spines.values():
        spine.set_color("#233047")
    ax.spines["top"].set_visible(False)
    ax.spines["right"].set_visible(False)
    ax.title.set_color("#E7EDF5")


def build_severity_chart(findings, path):
    counts = Counter(f["severity"] for f in findings)
    values = [counts.get(s, 0) for s in SEVERITY_ORDER]
    colors = [SEVERITY_COLORS[s] for s in SEVERITY_ORDER]

    fig, ax = plt.subplots(figsize=(6, 3.6), dpi=150)
    bars = ax.bar(SEVERITY_ORDER, values, color=colors, width=0.55)
    for bar, val in zip(bars, values):
        if val > 0:
            ax.text(bar.get_x() + bar.get_width() / 2, val + 0.05, str(val),
                    ha="center", va="bottom", color="#E7EDF5", fontsize=10, fontweight="bold")
    ax.set_title("Drift findings by severity", fontsize=12, fontweight="bold", loc="left", pad=14)
    ax.set_ylim(0, max(values + [1]) + 1)
    _style_axes(ax)
    fig.tight_layout()
    fig.savefig(path, facecolor=fig.get_facecolor())
    plt.close(fig)


def build_resource_chart(findings, path):
    counts = Counter(f["resource"] for f in findings)
    items = sorted(counts.items(), key=lambda kv: kv[1])
    labels = [k for k, v in items]
    values = [v for k, v in items]

    fig, ax = plt.subplots(figsize=(6.5, 3.6), dpi=150)
    ax.barh(labels, values, color="#4FC3E8", height=0.5)
    for i, val in enumerate(values):
        ax.text(val + 0.05, i, str(val), va="center", color="#E7EDF5", fontsize=9)
    ax.set_title("Drift findings by resource", fontsize=12, fontweight="bold", loc="left", pad=14)
    _style_axes(ax)
    fig.tight_layout()
    fig.savefig(path, facecolor=fig.get_facecolor())
    plt.close(fig)


def write_markdown(findings, path):
    order = {s: i for i, s in enumerate(SEVERITY_ORDER)}
    findings_sorted = sorted(findings, key=lambda f: order.get(f["severity"], 9))
    counts = Counter(f["severity"] for f in findings)

    lines = [
        "# Landing Zone Drift Report", "",
        f"**Findings:** {len(findings)} "
        f"({counts.get('Critical', 0)} critical, {counts.get('High', 0)} high, "
        f"{counts.get('Medium', 0)} medium, {counts.get('Low', 0)} low)", "",
        "| Severity | Resource | Issue | Detail |",
        "|---|---|---|---|",
    ]
    for f in findings_sorted:
        lines.append(f"| {f['severity']} | {f['resource']} | {f['issue']} | {f['detail']} |")
    if not findings:
        lines.append("No drift detected. Live state matches the Terraform baseline.")
    Path(path).write_text("\n".join(lines), encoding="utf-8")


def write_csv(findings, path):
    import csv
    order = {s: i for i, s in enumerate(SEVERITY_ORDER)}
    findings_sorted = sorted(findings, key=lambda f: order.get(f["severity"], 9))
    with open(path, "w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=["severity", "resource", "issue", "detail"])
        writer.writeheader()
        writer.writerows(findings_sorted)


def main():
    args = parse_args()
    expected = load_json(args.expected)
    live = load_json(args.live)
    findings = evaluate(expected, live)

    md_path = f"{args.output}.md"
    csv_path = f"{args.output}.csv"
    sev_chart = f"{args.output}_severity_chart.png"
    res_chart = f"{args.output}_resource_chart.png"

    write_markdown(findings, md_path)
    write_csv(findings, csv_path)
    build_severity_chart(findings, sev_chart)
    build_resource_chart(findings, res_chart)

    print(f"Drift findings: {len(findings)}")
    for f in findings:
        print(f"  [{f['severity']}] {f['resource']} — {f['issue']}")
    print(f"\n-> {md_path}\n-> {csv_path}\n-> {sev_chart}\n-> {res_chart}")


if __name__ == "__main__":
    main()
