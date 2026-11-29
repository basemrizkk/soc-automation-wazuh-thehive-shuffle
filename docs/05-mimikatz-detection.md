# 05: Mimikatz Detection

Goal: detect credential-dumping tooling (MITRE **T1003**, OS Credential Dumping) on the Windows endpoint and raise a high-severity Wazuh alert.

> Run Mimikatz **only** on a lab machine you own. Mimikatz is flagged by Defender and most AVs. For the lab, add an exclusion for the working folder.

## 1. Generate the telemetry

Mimikatz 2.2.0 (20220919) is downloaded from the official releases page and run from PowerShell:

```powershell
cd C:\Users\<user>\Desktop\mimikatz_trunk\x64
.\mimikatz.exe
```

| Download | Execution |
|---|---|
| ![](../screenshots/05-detection/01-mimikatz-release-download.png) | ![](../screenshots/05-detection/02-mimikatz-executed-on-endpoint.png) |

## 2. Look at the raw event

Sysmon logs the launch as **Event ID 1 (Process Create)**. Before any custom rule exists:

- The `wazuh-alerts-*` index has **no** Mimikatz result.
- The `wazuh-archives*` index (enabled in [docs/02](02-wazuh-server.md)) **does** have the raw event.

| Alerts index: no results | Archives index: 1 hit |
|---|---|
| ![](../screenshots/02-wazuh/07-no-mimikatz-in-alerts-index.png) | ![](../screenshots/02-wazuh/12-mimikatz-found-in-archives.png) |

Useful fields in the archived event:

| Field | Example value |
|---|---|
| `data.win.eventdata.originalFileName` | `mimikatz.exe` |
| `data.win.eventdata.image` | `C:\Users\<user>\Desktop\mimikatz_trunk\x64\mimikatz.exe` |
| `data.win.eventdata.description` / `product` | `mimikatz for Windows` / `mimikatz` |
| `data.win.eventdata.parentCommandLine` | `"PowerShell.exe" -noexit -command Set-Location ...` |
| `data.win.eventdata.hashes` | `MD5=…,SHA256=…,IMPHASH=…` (used by Shuffle) |

## 3. Write the custom rule

*Server management → Rules → Manage rules files → `local_rules.xml`* (or edit `/var/ossec/etc/rules/local_rules.xml`):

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

Save, then restart the manager so the rule loads: `systemctl restart wazuh-manager`. Full file: [`configs/wazuh/local_rules.xml`](../configs/wazuh/local_rules.xml)

![Custom rule in the dashboard](../screenshots/05-detection/03-custom-rule-100002.png)

### Why `originalFileName`?

`win.eventdata.image` is the path on disk, so an attacker can rename `mimikatz.exe` to anything. `originalFileName` comes from the PE header's version resource, so it stays `mimikatz.exe` after a rename. The `(?i)` flag makes the match case-insensitive. It is still evadable by recompiling or stripping the metadata, so pair it with behavioural rules (for example LSASS access, `sekurlsa::` command lines).

## 4. Confirm the alert

Run Mimikatz again and search `mimikatz` in `wazuh-alerts-*`:

| Field | Value |
|---|---|
| `rule.id` | `100002` |
| `rule.level` | `15` |
| `rule.description` | `Mimikatz Usage Detected` |
| `rule.mitre.id` / `tactic` / `technique` | `T1003` / Credential Access / OS Credential Dumping |

![Alert details](../screenshots/05-detection/04-alert-mimikatz-usage-detected.png)

Once the rule is live and the test is repeated, the overview dashboard shows the critical (level 15) alerts accumulating:

![Dashboard critical alerts](../screenshots/05-detection/05-dashboard-critical-alerts.png)

Next: forward this alert to Shuffle ([docs/06](06-shuffle-workflow.md)).
