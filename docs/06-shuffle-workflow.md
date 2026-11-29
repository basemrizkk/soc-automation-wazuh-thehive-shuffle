# 06: Shuffle Workflow (Enrichment, TheHive, Email)

Shuffle (cloud, [shuffler.io](https://shuffler.io)) receives the Wazuh alert, enriches the file hash and notifies the analyst. Import [`configs/shuffle/detection-enrichment-workflow.json`](../configs/shuffle/detection-enrichment-workflow.json) or build it by hand as below.

```
Webhook ─► SHA256-Hash ─► VirusTotal ─┬─► TheHive (create alert)
                                      └─► Email (notify analyst)
```

![Final workflow](../screenshots/06-shuffle/14-final-detection-workflow.png)

## 1. Webhook trigger

1. Create a workflow, drag in a **Webhook** trigger and click **Start**.
2. Copy the **Webhook URI**. It is the endpoint Wazuh posts to.

![Webhook trigger](../screenshots/06-shuffle/01-webhook-trigger-created.png)

## 2. Wazuh → Shuffle integration

On the Wazuh manager, add this to `/var/ossec/etc/ossec.conf` (inside `<ossec_config>`), then restart `wazuh-manager`:

```xml
<integration>
  <name>shuffle</name>
  <hook_url>https://shuffler.io/api/v1/hooks/webhook_<YOUR-SHUFFLE-WEBHOOK-ID></hook_url>
  <rule_id>100002</rule_id>
  <alert_format>json</alert_format>
</integration>
```

Only rule `100002` is forwarded, so Shuffle sees Mimikatz alerts and nothing else.

![Integration block](../screenshots/06-shuffle/02-wazuh-integration-block.png)

Run Mimikatz once. The execution shows up in the workflow's run history with the full Wazuh alert JSON:

![Workflow run received alert](../screenshots/06-shuffle/03-workflow-run-received-alert.png)

## 3. Extract the SHA-256

Node `SHA256-Hash`, app *Shuffle Tools*, action **Regex capture group**:

| Parameter | Value |
|---|---|
| Input data | `$exec.text.win.eventdata.hashes` |
| Regex | `SHA256=([0-9A-Fa-f]{64})` |

![Regex capture group](../screenshots/06-shuffle/04-sha256-regex-capture.png)

## 4. VirusTotal lookup

1. Create a VirusTotal account and copy your API key (*profile → API key*).
2. In Shuffle, authenticate the **VirusTotal v3** app with that key.
3. Node `Virustotal_v3_1`, action **Get a hash report**, `Id = $sha256-hash.group_0.#`.

The free API is limited to 4 requests per minute and 500 per day, which is fine for a lab.

| API key page (key redacted) | Hash lookup node |
|---|---|
| ![](../screenshots/06-shuffle/05-virustotal-api-key-page.png) | ![](../screenshots/06-shuffle/06-virustotal-hash-lookup-node.png) |

Results: the extracted hash, a `200` response and detailed reputation data (names, signature info, sandbox verdicts):

| Hash extracted + VT response | VT result for Mimikatz |
|---|---|
| ![](../screenshots/06-shuffle/07-hash-extracted-and-vt-response.png) | ![](../screenshots/06-shuffle/08-virustotal-result-mimikatz.png) |

## 5. Create the alert in TheHive

1. Authenticate the **TheHive** app: `apikey` = the service user's API key ([docs/03](03-thehive-docker.md)), `url` = `http://<THEHIVE-PUBLIC-IP>:9000`.
2. Node `TheHive_1`, action **Create alert**, with the body below (excerpt):

```json
{
  "type": "internal",
  "source": "Wazuh",
  "sourceRef": "$exec.id",
  "title": "Mimikatz detected on $exec.text.win.system.computer",
  "severity": 4, "tlp": 2, "pap": 2,
  "tags": ["T1003", "mimikatz", "credential-access", "wazuh"],
  "observables": [
    { "dataType": "hostname", "data": "$exec.text.win.system.computer", "tags": ["victim"] },
    { "dataType": "filename", "data": "mimikatz.exe", "tags": ["malicious-process"] }
  ]
}
```

The description is a Markdown table with host, process, user, parent process, command line and MITRE ID. See the full body in the exported workflow.

| TheHive authentication | Workflow with TheHive node |
|---|---|
| ![](../screenshots/06-shuffle/09-thehive-app-authentication.png) | ![](../screenshots/06-shuffle/10-workflow-with-thehive-node.png) |

## 6. Email the analyst

Node `email_1`, app **Email**, action `send_email_shuffle`. Subject:

```
[CRITICAL] Mimikatz Execution Detected | $exec.text.win.system.computer | Analyst Review Required
```

The body has an incident overview, affected endpoint, security assessment, recommended analyst actions and a **response link**. The link is the Webhook URL of the second workflow ([docs/07](07-active-response.md)).

| Email node succeeded | Test email received |
|---|---|
| ![](../screenshots/06-shuffle/11-email-node-success.png) | ![](../screenshots/06-shuffle/13-test-email-received.png) |

![TheHive alert created and email sent](../screenshots/06-shuffle/12-thehive-alert-created-and-email-sent.png)

## 7. End result

The analyst receives an email like this for every Mimikatz detection, and the same incident is waiting in TheHive:

| Email (overview) | Email (details) |
|---|---|
| ![](../screenshots/06-shuffle/15-analyst-email-overview.png) | ![](../screenshots/06-shuffle/16-analyst-email-details.png) |

## Notes

- After importing the workflow JSON you must re-select the VirusTotal and TheHive authentications. Credentials are never exported.
- Shuffle runs in the cloud, so the Wazuh manager must be able to reach `shuffler.io` outbound, and Shuffle must reach TheHive on port 9000.
