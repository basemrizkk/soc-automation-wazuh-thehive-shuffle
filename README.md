
# SOC Automation: Detect → Enrich → Alert → Respond

An end-to-end SOC automation and incident response lab built around **Wazuh, Shuffle, TheHive, and VirusTotal**.

This project demonstrates how security telemetry can be transformed into an actionable security incident, enriched with threat intelligence, reviewed by a human analyst, and handled through an automated response workflow.

A Windows 10 endpoint forwards Sysmon telemetry to Wazuh, where a custom detection rule identifies Mimikatz credential dumping activity. Shuffle orchestrates the response pipeline, enriches the file hash using VirusTotal, creates an incident in TheHive, and notifies the analyst by email.

Once the analyst approves the response, Shuffle communicates with the Wazuh API to execute an Active Response command that terminates the malicious process on the affected endpoint.

**The key principle: Automated detection and enrichment, with human-approved response.**

---

## Architecture Overview

![SOC Automation Architecture](architecture/architecture-diagram.png)

## Project Demo

Watch the complete SOC automation workflow in action, from detecting Mimikatz execution to analyst-approved process termination.

[**▶ Watch Full Demo (MP4)**](demo/SOC-Automation-Demo.mp4)

The demonstration covers:

- Mimikatz execution and Wazuh detection.
- Automated hash enrichment using VirusTotal.
- Incident creation in TheHive.
- Analyst email notification and approval.
- Wazuh Active Response terminating the malicious process.

## End-to-End Data Flow

![SOC Automation Data Flow](architecture/data-flow-diagram.png)

For a detailed explanation of both Shuffle workflows, see [Workflow Description](architecture/workflow-description.md).

---

## Project Workflow

| Stage | Component | Description |
|---|---|---|
| 01. Collect | Sysmon + Wazuh Agent | Collects Windows endpoint telemetry and forwards events to Wazuh. |
| 02. Detect | Wazuh | Custom rule detects Mimikatz execution using PE metadata. |
| 03. Forward | Wazuh Integration | Sends matching security alerts to a Shuffle webhook. |
| 04. Enrich | Shuffle + VirusTotal | Extracts the SHA-256 hash and queries VirusTotal API v3. |
| 05. Investigate | TheHive | Creates an incident containing host details, process information, and observables. |
| 06. Notify | Shuffle | Sends the analyst an email containing incident details and an approval link. |
| 07. Respond | Shuffle + Wazuh Active Response | Executes the process termination command after analyst approval. |

## Detection Logic

The detection mechanism uses a custom Wazuh rule:

- **Rule ID:** `100002`
- **Severity:** Level 15
- **MITRE ATT&CK:** `T1003 – OS Credential Dumping`
- **Event Source:** Sysmon Event ID 1 (Process Creation)
- **Detection Field:** `win.eventdata.originalFileName`

The rule matches the executable's PE metadata rather than relying only on its filename.

This allows the detection to identify Mimikatz even if the executable has been renamed.

### Custom Wazuh Rule

```xml
<rule id="100002" level="15">
  <if_group>sysmon_event1</if_group>
  <field name="win.eventdata.originalFileName" type="pcre2">(?i)mimikatz\.exe</field>
  <description>Mimikatz Usage Detected</description>
  <mitre>
    <id>T1003</id>
  </mitre>
</rule>
```

### MITRE ATT&CK Mapping

| Technique ID | Technique Name | Tactic |
|---|---|---|
| T1003 | OS Credential Dumping | Credential Access |

---

## Technology Stack

| Layer | Technology | Deployment |
|---|---|---|
| Endpoint | Windows 10 Pro + Sysmon | Local VMware VM |
| SIEM / XDR | Wazuh 4.14 | Azure VM – Ubuntu 24.04 |
| Case Management | TheHive 5.2.8 + Cassandra 4 | Azure VM – Docker Compose |
| SOAR | Shuffle | Cloud SaaS |
| Threat Intelligence | VirusTotal API v3 | Cloud SaaS |
| Attack Simulation | Mimikatz 2.2.0 | Isolated Windows 10 VM |
| Cloud Infrastructure | Microsoft Azure – Spain Central | Two VMs + Network Security Groups |

---

## Repository Structure

```text
.
├── README.md
├── LICENSE
│
├── demo/
│   └── SOC-Automation-Demo.mp4
│
├── architecture/
│   ├── architecture-diagram.png
│   ├── data-flow-diagram.png
│   ├── workflow-description.svg
│   └── workflow-description.md
│
├── docs/
│   ├── 01-azure-setup.md
│   ├── 02-wazuh-server.md
│   ├── 03-thehive-docker.md
│   ├── 04-windows-agent-sysmon.md
│   ├── 05-mimikatz-detection.md
│   ├── 06-shuffle-workflow.md
│   └── 07-active-response.md
│
├── configs/
│   ├── wazuh/
│   │   ├── ossec.conf
│   │   ├── ossec-agent-windows.conf
│   │   ├── local_rules.xml
│   │   └── active-response-windows/
│   │       └── kill-process.cmd
│   │
│   ├── sysmon/
│   │   └── sysmonconfig.xml
│   │
│   ├── thehive/
│   │   └── docker-compose.yml
│   │
│   └── shuffle/
│       ├── detection-enrichment-workflow.json
│       └── analyst-approval-handler-workflow.json
│
├── screenshots/
│   ├── 01-azure/
│   ├── 02-wazuh/
│   ├── 03-thehive/
│   ├── 04-windows/
│   ├── 05-detection/
│   ├── 06-shuffle/
│   └── 07-active-response/
│
└── .gitignore
```

---

## Screenshots & Implementation Evidence

The following screenshots demonstrate the complete detection-to-response lifecycle.

### 1. Detection & Threat Intelligence Enrichment

| Wazuh Detection | VirusTotal Enrichment | TheHive Incident |
|---|---|---|
| ![Wazuh Detection](screenshots/05-detection/04-alert-mimikatz-usage-detected.png) | ![VirusTotal Result](screenshots/06-shuffle/08-virustotal-result-mimikatz.png) | ![TheHive Incident](screenshots/03-thehive/10-alert-details-enriched.png) |

### 2. Analyst Approval & Automated Response

| Analyst Notification | Before Approval | After Approval |
|---|---|---|
| ![Analyst Email](screenshots/06-shuffle/15-analyst-email-overview.png) | ![Process Running](screenshots/07-active-response/08-mimikatz-running-before-approval.png) | ![Process Terminated](screenshots/07-active-response/10-mimikatz-terminated-after-approval.png) |

---

## Build It Yourself

The project documentation is organized into seven implementation stages.

| Step | Documentation | Description |
|---|---|---|
| 01 | [Azure Infrastructure Setup](docs/01-azure-setup.md) | Deploy two Ubuntu VMs and configure NSG rules. |
| 02 | [Wazuh Server Deployment](docs/02-wazuh-server.md) | Install Wazuh, configure firewall rules, and enable archives. |
| 03 | [TheHive Deployment](docs/03-thehive-docker.md) | Deploy TheHive using Docker Compose and configure organization, users, and API access. |
| 04 | [Windows Agent & Sysmon](docs/04-windows-agent-sysmon.md) | Install and configure Sysmon and the Wazuh agent. |
| 05 | [Mimikatz Detection](docs/05-mimikatz-detection.md) | Implement the custom detection rule and configure the required event archives. |
| 06 | [Shuffle Automation](docs/06-shuffle-workflow.md) | Configure hash enrichment, TheHive integration, and analyst email notification. |
| 07 | [Active Response](docs/07-active-response.md) | Implement analyst-approved process termination through the Wazuh API. |

### Configuration & Credentials

Before reusing the exported configurations, replace the following placeholders with your own environment values.

| Placeholder | Description |
|---|---|
| `<WAZUH-MANAGER-PUBLIC-IP>` | Public IP address of the Wazuh VM. |
| `<THEHIVE-PUBLIC-IP>` | Public IP address of the TheHive VM. |
| `<YOUR-SHUFFLE-WEBHOOK-ID>` | Shuffle webhook ID used to receive Wazuh alerts. |
| `analyst@example.com` | Analyst email address configured in Shuffle. |
| `Basic <BASE64(wazuh-wui:PASSWORD)>` | Encoded Wazuh API credentials. |

**Important:**

- API keys and credentials are not included in the exported Shuffle workflows.
- Recreate the VirusTotal and TheHive authentication configurations inside Shuffle after importing the workflows.
- Never commit real API keys, passwords, webhook URLs, or sensitive infrastructure details to GitHub.

Refer to [Active Response Documentation](docs/07-active-response.md) for Wazuh API authentication details.

---

## Security & Lab Disclaimer

**This project was developed and tested in an isolated lab environment.**

- Mimikatz was executed only on a Windows lab VM owned and controlled by me.
- No production endpoints or third-party systems were targeted.
- Public IP addresses, webhook identifiers, API keys, passwords, and account details have been removed or replaced with placeholders.
- Configuration files and screenshots have been reviewed to avoid exposing sensitive information.

This project is intended for educational purposes, SOC engineering practice, and controlled security testing.

---

## Credits & References

This project builds upon several open-source tools and community resources:

- [Sysmon-Modular](https://github.com/olafhartong/sysmon-modular) – By Olaf Hartong. The included `sysmonconfig.xml` is a modified version.
- [TheHive Docker](https://github.com/0xkr3pt0n/TheHive-docker) – By 0xkr3pt0n. The included Docker Compose configuration is derived from this project.
- [Mimikatz](https://github.com/gentilkiwi/mimikatz) – By Benjamin Delpy. Used exclusively as a controlled test payload.
- [Wazuh Documentation](https://documentation.wazuh.com/)
- [TheHive Documentation](https://docs.strangebee.com/)
- [Shuffle Documentation](https://shuffler.io/docs)
- [VirusTotal API Documentation](https://docs.virustotal.com/)

---

## License

This project is licensed under the [MIT License](LICENSE).

Third-party components and derived configurations remain subject to their respective original licenses.
