# 07: Active Response (Analyst-Approved Kill Process)

When the analyst clicks the link in the alert email, a second Shuffle workflow tells the Wazuh manager to run a script on the endpoint that terminates the process.

```
Analyst click ─► Shuffle webhook ─► POST /security/user/authenticate ─► PUT /active-response
                                       (JWT)                             !kill-process.cmd on agent 001
```

## 1. The response script on the endpoint

Create `kill-process.cmd` in the agent's `active-response\bin` folder (PowerShell as Administrator):

```powershell
$dir = "C:\Program Files (x86)\ossec-agent\active-response\bin"
Set-Content -Path "$dir\kill-process.cmd" -Encoding ASCII -Value @'
@echo off
taskkill /F /IM mimikatz.exe >> "C:\Program Files (x86)\ossec-agent\active-response\active-responses.log" 2>&1
exit /b 0
'@
```

The script force-kills `mimikatz.exe` and appends the result to `active-responses.log`. The agent forwards that log to the manager ([docs/04](04-windows-agent-sysmon.md)). Source: [`configs/wazuh/active-response-windows/kill-process.cmd`](../configs/wazuh/active-response-windows/kill-process.cmd)

![kill-process.cmd created](../screenshots/07-active-response/01-kill-process-cmd-created.png)

## 2. Test it by hand with the Wazuh API

On the manager, get a JWT from the API (port 55000) and send the Active Response command to agent `001`:

```bash
TOKEN=$(curl -sk -u <API_USER>:'<API_PASSWORD>' -X POST \
  "https://localhost:55000/security/user/authenticate?raw=true")

curl -sk -X PUT "https://localhost:55000/active-response?agents_list=001" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{"command":"!kill-process.cmd","arguments":[],"alert":{}}'
```

A successful call returns `"AR command was sent to all agents"` with `total_affected_items: 1`. The `!` prefix runs a script that already exists on the agent, so no `<command>` / `<active-response>` block is needed in the manager config. The credentials and token in the screenshot are redacted.

Allow the API port first: `ufw allow 55000/tcp` plus the Azure NSG rule.

![Manual API test](../screenshots/07-active-response/02-api-auth-and-manual-active-response.png)

Result on the endpoint: the Mimikatz prompt exits straight back to PowerShell.

![Manual test: process terminated](../screenshots/07-active-response/06-manual-test-process-terminated.png)

## 3. Build the Shuffle workflow

Import [`configs/shuffle/analyst-approval-handler-workflow.json`](../configs/shuffle/analyst-approval-handler-workflow.json) or build it by hand. It has a Webhook trigger and two **HTTP** nodes:

| Node | Method and URL | Details |
|---|---|---|
| `Wazuh_auth` | `POST https://<WAZUH-MANAGER-PUBLIC-IP>:55000/security/user/authenticate?raw=true` | Header `Authorization: Basic <BASE64(user:password)>`. Returns the JWT in the body |
| `Wazuh_kill` | `PUT https://<WAZUH-MANAGER-PUBLIC-IP>:55000/active-response?agents_list=001` | Headers `Authorization: Bearer $wazuh_auth.body` and `Content-Type: application/json`. Body `{"command":"!kill-process.cmd","arguments":[],"alert":{}}` |

Generate the Basic value on the manager, **without ever committing it**:

```bash
echo -n '<API_USER>:<API_PASSWORD>' | base64
```

| `Wazuh_auth` node | Its result (JWT redacted) |
|---|---|
| ![](../screenshots/07-active-response/03-shuffle-wazuh-auth-node.png) | ![](../screenshots/07-active-response/04-wazuh-auth-node-result.png) |

![Wazuh_kill node](../screenshots/07-active-response/05-shuffle-wazuh-kill-node.png)
![Analyst Approval Handler workflow](../screenshots/07-active-response/07-analyst-approval-handler-workflow.png)

## 4. Connect it to the alert email

Copy this workflow's **Webhook URI** into the email body of `email_1` in the first workflow ([docs/06](06-shuffle-workflow.md)), under *Response Action → [EXECUTE PROCESS TERMINATION]*.

![Response link in the email](../screenshots/07-active-response/08-email-response-link.png)

## 5. End-to-end test

1. Run `mimikatz.exe` on the endpoint. The prompt stays open.
2. Wazuh raises rule `100002`, Shuffle enriches it and creates the TheHive alert, and the analyst gets the email.
3. The analyst reviews the alert and clicks the response link.
4. The webhook answers `{"success": true, "execution_id": ...}` and the workflow runs.
5. The Mimikatz process is killed and its window returns to the PowerShell prompt.

| Before approval | Webhook response | After approval |
|---|---|---|
| ![](../screenshots/07-active-response/09-mimikatz-running-before-approval.png) | ![](../screenshots/07-active-response/10-approval-webhook-triggered.png) | ![](../screenshots/07-active-response/11-mimikatz-terminated-after-approval.png) |

## Security considerations

- The webhook link is the only gate, and it is **unauthenticated**. Anyone who obtains it can run the kill. Add authentication or a confirmation page.
- The Basic credentials are embedded in the workflow. Use Shuffle's authentication store, a dedicated least-privilege Wazuh API user and TLS verification.
- `taskkill /F /IM mimikatz.exe` is intentionally narrow. A production script should receive the PID or process path from the alert and log who approved the action.
- The agent ID is hardcoded to `001`. Take it from `$exec.agent.id`.
