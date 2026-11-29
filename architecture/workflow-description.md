# Workflow Description

Two diagrams accompany this file:

- [`architecture-diagram.png`](architecture-diagram.png): layers (detection, analysis and enrichment, incident management, response)
- [`data-flow-diagram.png`](data-flow-diagram.png): the numbered network flow below

## Components

| Component | Role |
|---|---|
| Windows 10 + Wazuh agent + Sysmon | Generates telemetry and executes the response |
| Wazuh manager | Decodes events, applies rules, raises alerts, exposes the API used for Active Response |
| Shuffle | SOAR: orchestrates enrichment, case creation, notification and response |
| VirusTotal | Hash reputation |
| TheHive | Alert and case management for the analyst |
| Analyst | Reviews the alert and approves the response |

## Workflow 1: Detection and enrichment (`SOC-Automation-Project`)

Exported as [`configs/shuffle/detection-enrichment-workflow.json`](../configs/shuffle/detection-enrichment-workflow.json).

```
Webhook_1 ──► SHA256-Hash ──► Virustotal_v3_1 ──┬──► TheHive_1  (create alert)
 (Wazuh alert)  (regex)        (get a hash report) └──► email_1    (notify analyst)
```

| Node | App / action | Notes |
|---|---|---|
| `Webhook_1` | Webhook trigger | Receives the Wazuh alert JSON (rule `100002`) |
| `SHA256-Hash` | Shuffle Tools, *Regex capture group* | Input `$exec.text.win.eventdata.hashes`, regex `SHA256=([0-9A-Fa-f]{64})` |
| `Virustotal_v3_1` | VirusTotal v3, *Get a hash report* | `id = $sha256-hash.group_0.#` |
| `TheHive_1` | TheHive, *Create alert* | Severity 4 (critical), TLP/PAP AMBER, tags `T1003`, `mimikatz`, `credential-access`, `wazuh`. Observables: hostname and filename |
| `email_1` | Email, *send_email_shuffle* | Incident summary plus the response link |

## Workflow 2: Analyst approval and response (`Analyst Approval Handler`)

Exported as [`configs/shuffle/analyst-approval-handler-workflow.json`](../configs/shuffle/analyst-approval-handler-workflow.json).

```
Webhook_1 ──► Wazuh_auth (POST /security/user/authenticate) ──► Wazuh_kill (PUT /active-response)
 (analyst click)        returns a JWT                              command: !kill-process.cmd
```

The URL of `Webhook_1` is the link in the analyst email.

## Numbered data flow

These steps match [`data-flow-diagram.png`](data-flow-diagram.png).

| # | Flow |
|---|---|
| 1 | The Windows 10 client sends events to the Wazuh manager |
| 2 | The Wazuh manager receives and processes the events |
| 3 | Wazuh sends the alert to Shuffle |
| 4 | Shuffle enriches the IOCs (VirusTotal) |
| 5 | Shuffle sends the alert to TheHive |
| 6 | Shuffle emails the analyst |
| 7 | The analyst receives the email and replies by clicking the response link |
| 8 | The click sends a response request to Shuffle |
| 9 | Shuffle sends the response action to Wazuh |
| 10 | Wazuh performs the Active Response on the endpoint (kill process) |

## Design decisions

- **Archives enabled.** By default, Wazuh only indexes events that match a rule. Enabling `logall_json` and the `wazuh-archives*` index lets you see raw events (for example, Mimikatz before a rule existed) and build detections from them. See [docs/05](../docs/05-mimikatz-detection.md).
- **`originalFileName` instead of `image`.** The PE metadata survives a rename of `mimikatz.exe`.
- **Human in the loop.** Enrichment and case creation are automatic. Containment requires an analyst click.
- **`!kill-process.cmd`.** The `!` prefix runs a script that already exists on the agent. No `<command>` block is needed in the manager config.
