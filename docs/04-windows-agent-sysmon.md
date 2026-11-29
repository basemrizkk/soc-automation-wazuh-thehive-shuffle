# 04: Windows Agent and Sysmon

The endpoint is a Windows 10 Pro VM (build 19041). Sysmon provides detailed process telemetry. The Wazuh agent forwards it.

## 1. Install Sysmon

Download Sysmon from [Microsoft Sysinternals](https://learn.microsoft.com/sysinternals/downloads/sysmon) and use the config in [`configs/sysmon/sysmonconfig.xml`](../configs/sysmon/sysmonconfig.xml). It is a modified [Sysmon-Modular](https://github.com/olafhartong/sysmon-modular) build with MITRE ATT&CK technique tagging.

Run PowerShell **as Administrator** in the folder that holds both files:

```powershell
.\Sysmon64.exe -i .\sysmonconfig.xml
Get-Service Sysmon*        # Status: Running
```

![Sysmon install](../screenshots/04-sysmon-agent/01-sysmon-install.png)

Confirm events are being written. In *Event Viewer → Applications and Services Logs → Microsoft → Windows → Sysmon → Operational* you should see events such as Event ID 7 (image loaded), 11 (file created), 13 (registry value set) and 17 (pipe created):

![Sysmon in Event Viewer](../screenshots/04-sysmon-agent/02-sysmon-events-in-event-viewer.png)

## 2. Install the Wazuh agent

In the Wazuh dashboard, *Endpoints → Deploy new agent*. Choose Windows, enter the manager address and an agent name, then run the generated command as Administrator:

```powershell
Invoke-WebRequest -Uri https://packages.wazuh.com/4.x/windows/wazuh-agent-4.14.11-1.msi `
  -OutFile $env:tmp\wazuh-agent
msiexec.exe /i $env:tmp\wazuh-agent /q `
  WAZUH_MANAGER='<WAZUH-MANAGER-PUBLIC-IP>' WAZUH_AGENT_NAME='WindowsPC01-basem'
NET START WazuhSvc
```

![Agent install command](../screenshots/04-sysmon-agent/03-wazuh-agent-install.png)

## 3. Tell the agent to collect Sysmon

Edit `C:\Program Files (x86)\ossec-agent\ossec.conf` and add the Sysmon channel under *Log analysis*, then restart the agent service:

```xml
<localfile>
  <location>Microsoft-Windows-Sysmon/Operational</location>
  <log_format>eventchannel</log_format>
</localfile>

<localfile>
  <location>active-response\active-responses.log</location>
  <log_format>syslog</log_format>
</localfile>
```

The second block forwards the Active Response log back to the manager ([docs/07](07-active-response.md)). Full file: [`configs/wazuh/ossec-agent-windows.conf`](../configs/wazuh/ossec-agent-windows.conf)

![Agent ossec.conf](../screenshots/04-sysmon-agent/04-agent-ossec-conf-sysmon-channel.png)

```powershell
Restart-Service -Name WazuhSvc
```

## 4. Verify

In the dashboard, *Endpoints* should show the agent as **active** (agent `001`). Searching `sysmon` in *Discover* returns events with `data.win.system.providerName: Microsoft-Windows-Sysmon`.

| Agent active | Sysmon events in Discover |
|---|---|
| ![](../screenshots/02-wazuh/06-agent-active-in-dashboard.png) | ![](../screenshots/04-sysmon-agent/05-sysmon-events-in-wazuh-discover.png) |
