# 02: Wazuh Server

Wazuh 4.14 is installed all-in-one (indexer, server, Filebeat, dashboard) on the Ubuntu 24.04 VM.

## 1. Connect and install

```bash
ssh <user>@<WAZUH-MANAGER-PUBLIC-IP>
sudo su
# Wazuh assisted all-in-one installation, see https://documentation.wazuh.com
curl -sO https://packages.wazuh.com/4.14/wazuh-install.sh
bash wazuh-install.sh -a
```

The installer finishes with a summary containing the generated `admin` credentials for the dashboard. **Store them in a password manager. Never paste them into a repo or screenshot.** The screenshot below has that line redacted.

![SSH into Wazuh server](../screenshots/02-wazuh/01-ssh-into-wazuh-server.png)
![Installer output](../screenshots/02-wazuh/02-wazuh-install-output.png)

## 2. Verify

```bash
systemctl status wazuh-manager.service
```

![Manager running](../screenshots/02-wazuh/03-wazuh-manager-service-running.png)

Open `https://<WAZUH-MANAGER-PUBLIC-IP>` (port 443) and log in with `admin`.

![Dashboard login](../screenshots/02-wazuh/04-wazuh-dashboard-login.png)
![Dashboard, no agents yet](../screenshots/02-wazuh/05-dashboard-no-agents-yet.png)

## 3. Open the firewall for agents

```bash
ufw allow 1515    # agent enrollment
ufw allow 1514    # agent events
ufw allow 55000/tcp   # Wazuh API, used later by Shuffle for Active Response
```

Also create the matching Azure NSG rules ([docs/01](01-azure-setup.md)).

![ufw rules and archives folder](../screenshots/02-wazuh/09-ufw-ports-and-archives-folder.png)

## 4. Enable archives (see every event)

By default, Wazuh stores only events that **match a rule** in the `wazuh-alerts-*` index. Not all Sysmon events produce an alert, so some activity (including Mimikatz before a rule existed) was invisible in the dashboard. To keep **all** events:

**a) Manager: `/var/ossec/etc/ossec.conf`**

```bash
cp /var/ossec/etc/ossec.conf ~/ossec_backup.conf
nano /var/ossec/etc/ossec.conf
```

```xml
<global>
  <jsonout_output>yes</jsonout_output>
  <alerts_log>yes</alerts_log>
  <logall>yes</logall>
  <logall_json>yes</logall_json>
  ...
</global>
```

```bash
systemctl restart wazuh-manager.service
ls -la /var/ossec/logs/archives     # archives.json / archives.log appear
```

![logall settings](../screenshots/02-wazuh/08-enable-logall-in-manager-ossec-conf.png)

**b) Filebeat: `/etc/filebeat/filebeat.yml`** (ship archives to the indexer)

```yaml
filebeat.modules:
  - module: wazuh
    alerts:
      enabled: true
    archives:
      enabled: true      # was false
```

```bash
systemctl restart filebeat
```

![Filebeat archives](../screenshots/02-wazuh/10-filebeat-archives-enabled.png)

**c) Dashboard: create the index pattern**

*Dashboard management → Index patterns → Create* with pattern `wazuh-archives*` and time field `timestamp`.

![wazuh-archives index pattern](../screenshots/02-wazuh/11-wazuh-archives-index-pattern.png)

## 5. Result

A search for `mimikatz` against `wazuh-alerts-*` returns **no results** (no rule yet). The same search against `wazuh-archives*` finds the raw Sysmon event. That raw event is what the custom rule is built from ([docs/05](05-mimikatz-detection.md)).

| `wazuh-alerts-*` | `wazuh-archives*` |
|---|---|
| ![](../screenshots/02-wazuh/07-no-mimikatz-in-alerts-index.png) | ![](../screenshots/02-wazuh/12-mimikatz-found-in-archives.png) |

Final manager config: [`configs/wazuh/ossec.conf`](../configs/wazuh/ossec.conf)

> **Disk note:** archives grow fast. Rotate or delete old archive indices in a long-running deployment.
