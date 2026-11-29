# SOC Automation: Detect → Enrich → Alert → Respond

An end-to-end, cloud-hosted SOC automation lab. A Windows 10 endpoint sends Sysmon telemetry to **Wazuh**. A custom rule detects **Mimikatz** credential dumping. **Shuffle** (SOAR) enriches the file hash with **VirusTotal**, opens an alert in **TheHive**, and emails the analyst. The email carries a one-click response link. When the analyst approves, Shuffle calls the Wazuh API and an **Active Response** script kills the malicious process on the endpoint.

![SOC Automation & Incident Response](architecture/architecture-diagram.png)

> **Lab only.** Mimikatz was run on an isolated lab VM that I own. All public IPs, webhook IDs, API keys, passwords and account details have been removed or replaced with placeholders (`<LIKE-THIS>`) in both the configs and the screenshots.

---

## What it does

1. **Collect.** The Wazuh agent on Windows 10 ships Sysmon events (`Microsoft-Windows-Sysmon/Operational`) to the Wazuh manager.
2. **Detect.** Custom rule `100002` (level 15, MITRE **T1003**) matches Sysmon Event 1 where `originalFileName` is `mimikatz.exe`. It matches on PE metadata rather than the file name, so renaming the binary does not evade it.
3. **Forward.** The Wazuh `shuffle` integration sends rule `100002` alerts to a Shuffle webhook.
4. **Enrich.** Shuffle extracts the SHA-256 from the Sysmon `hashes` field and queries VirusTotal v3.
5. **Case management.** Shuffle creates an alert in TheHive with host, process, user, parent process, command line, tags and observables.
6. **Notify.** Shuffle emails the analyst a summary with a response link.
7. **Respond.** When the analyst clicks the link, a second Shuffle workflow authenticates to the Wazuh API and sends an Active Response command (`!kill-process.cmd`) to the agent. The process is terminated.

![Data flow](architecture/data-flow-diagram.png)

Details: [`architecture/workflow-description.md`](architecture/workflow-description.md)

## Stack

| Layer | Tool | Where it runs |
|---|---|---|
| Endpoint | Windows 10 Pro + Sysmon (Sysmon-Modular based config) | Local VM |
| SIEM / XDR | Wazuh 4.14 (manager, indexer, dashboard, Filebeat) | Azure VM, Ubuntu 24.04 |
| Case management | TheHive 5.2.8 + Cassandra 4 (Docker Compose) | Azure VM, Ubuntu 24.04 |
| SOAR | Shuffle (cloud, shuffler.io) | SaaS |
| Threat intel | VirusTotal API v3 | SaaS |
| Attack simulation | Mimikatz 2.2.0 | Windows 10 lab VM |
| Cloud | Microsoft Azure (Spain Central) | 2 VMs + NSGs |

## Repository structure

```
.
├── README.md
├── LICENSE
├── architecture/
│   ├── architecture-diagram.png      # high-level view
│   ├── data-flow-diagram.png         # numbered data flow (10 steps)
│   ├── linkedin-flow-diagram.png/.svg # shareable flow diagram (1200x627)
│   └── workflow-description.md       # step-by-step explanation of both workflows
├── docs/
│   ├── 01-azure-setup.md
│   ├── 02-wazuh-server.md
│   ├── 03-thehive-docker.md
│   ├── 04-windows-agent-sysmon.md
│   ├── 05-mimikatz-detection.md
│   ├── 06-shuffle-workflow.md
│   └── 07-active-response.md
├── configs/
│   ├── wazuh/
│   │   ├── ossec.conf                 # manager config (logall + shuffle integration)
│   │   ├── ossec-agent-windows.conf   # Windows agent config
│   │   ├── local_rules.xml            # custom rule 100002
│   │   └── active-response-windows/kill-process.cmd
│   ├── sysmon/sysmonconfig.xml
│   ├── thehive/docker-compose.yml
│   └── shuffle/
│       ├── detection-enrichment-workflow.json
│       └── analyst-approval-handler-workflow.json
├── screenshots/                       # 01-azure … 07-active-response
└── .gitignore
```

## Build it yourself

Follow the docs in order:

1. [Azure setup](docs/01-azure-setup.md): two Ubuntu VMs, NSG rules
2. [Wazuh server](docs/02-wazuh-server.md): install, firewall, enable archives
3. [TheHive with Docker](docs/03-thehive-docker.md): deploy, org and users, API key
4. [Windows agent + Sysmon](docs/04-windows-agent-sysmon.md)
5. [Mimikatz detection](docs/05-mimikatz-detection.md): custom rule, why archives matter
6. [Shuffle workflow](docs/06-shuffle-workflow.md): enrichment, TheHive, email
7. [Active Response](docs/07-active-response.md): analyst-approved process kill

To reuse the configs, replace these placeholders:

| Placeholder | Meaning |
|---|---|
| `<WAZUH-MANAGER-PUBLIC-IP>` | Public IP of the Wazuh VM |
| `<THEHIVE-PUBLIC-IP>` | Public IP of the TheHive VM |
| `<YOUR-SHUFFLE-WEBHOOK-ID>` | ID of the Shuffle webhook that receives Wazuh alerts |
| `analyst@example.com` | Analyst mailbox in the Shuffle email node |
| `Basic <BASE64(wazuh-wui:PASSWORD)>` | Wazuh API credentials (see [docs/07](docs/07-active-response.md)) |

API keys are **not** stored in the exported workflows. Re-create the VirusTotal and TheHive authentications inside Shuffle after importing.

## Detection logic

```xml
<rule id="100002" level="15">
  <if_group>sysmon_event1</if_group>
  <field name="win.eventdata.originalFileName" type="pcre2">(?i)mimikatz\.exe</field>
  <description>Mimikatz Usage Detected</description>
  <mitre><id>T1003</id></mitre>
</rule>
```

| MITRE ATT&CK | Technique |
|---|---|
| T1003 | OS Credential Dumping (Credential Access) |

## Screenshots at a glance

| Detection | Enrichment | Case in TheHive |
|---|---|---|
| ![](screenshots/05-detection/04-alert-mimikatz-usage-detected.png) | ![](screenshots/06-shuffle/08-virustotal-result-mimikatz.png) | ![](screenshots/03-thehive/13-alert-details-enriched.png) |

| Analyst email | Before approval | After approval |
|---|---|---|
| ![](screenshots/06-shuffle/15-analyst-email-overview.png) | ![](screenshots/07-active-response/09-mimikatz-running-before-approval.png) | ![](screenshots/07-active-response/11-mimikatz-terminated-after-approval.png) |

## Known limitations and hardening ideas

This is a lab. For anything beyond that:

- **Webhook link has no authentication.** Anyone holding the link can trigger the kill. Add a Shuffle auth header, a signed or expiring token, or a confirmation page.
- **The response is hardcoded.** The agent ID (`001`) and the process name (`mimikatz.exe`) are fixed. Pass them from the alert instead.
- **Wazuh API credentials are embedded in the workflow.** Move them to Shuffle authentication or a secrets store and use a least-privilege API user. TLS verification is off in the HTTP nodes and should be on.
- **Azure NSG rules allow `Any` source** on 22, 443 and 55000. Restrict them to known IPs. TheHive is served over plain HTTP on port 9000.
- **VirusTotal free tier:** 4 requests/min, 500/day, and not for commercial workflows.
- **Next steps:** more detections (LSASS access, `sekurlsa` command lines), endpoint isolation, case auto-assignment, a confirmation step before kill.

## Credits

- [Sysmon-Modular](https://github.com/olafhartong/sysmon-modular) by Olaf Hartong. `sysmonconfig.xml` is a modified build of it.
- [TheHive-docker](https://github.com/0xkr3pt0n/TheHive-docker) by 0xkr3pt0n. `docker-compose.yml` is derived from it.
- [Mimikatz](https://github.com/gentilkiwi/mimikatz) by Benjamin Delpy, used only as a controlled test payload.
- Wazuh, TheHive (StrangeBee), Shuffle and VirusTotal documentation.

## License

MIT. See [`LICENSE`](LICENSE). Third-party files keep their original licenses (see Credits).
