# 03: TheHive with Docker

TheHive **5.2.8** runs in Docker on its own Ubuntu 24.04 VM, with Cassandra 4 as the database. The Compose file is derived from [0xkr3pt0n/TheHive-docker](https://github.com/0xkr3pt0n/TheHive-docker).

## 1. Prepare the host

Install Docker and the Compose plugin, then clone the compose project.

```bash
ssh <user>@<THEHIVE-PUBLIC-IP>
sudo su
git clone https://github.com/0xkr3pt0n/TheHive-docker.git
cd TheHive-docker
```

![Java (Corretto) installed on the host](../screenshots/03-thehive/01-java-corretto-install.png)

## 2. Compose file

[`configs/thehive/docker-compose.yml`](../configs/thehive/docker-compose.yml)

| Service | Image | Notes |
|---|---|---|
| `cassandra` | `cassandra:4` | Persistent volume `cassandra_data`, healthcheck via `cqlsh` |
| `thehive` | `strangebee/thehive:5.2.8-1` | Waits for Cassandra to be healthy. Port `9000`. `TH_NO_CONFIG_CORTEX=true` |

```bash
docker compose up -d     # or `docker compose up` to follow the logs
docker compose ps
```

![docker compose up](../screenshots/03-thehive/02-docker-compose-up.png)

Allow port **9000** in the Azure NSG ([docs/01](01-azure-setup.md)), then browse to `http://<THEHIVE-PUBLIC-IP>:9000`.

![TheHive login](../screenshots/03-thehive/03-thehive-login-page.png)

## 3. Organisation and users

Log in with the default admin account and **change its password immediately**.

1. *Organisations* → the default organisation (`admin`) exists out of the box.
2. Create a dedicated organisation for the SOC.
3. Add two users to it:
   - an **analyst** (type *Normal*, profile `analyst`) for people,
   - a **service** user (type *Service*, profile `analyst`) used by Shuffle. In this lab it is named `SOUR`.
4. Open the service user and click **Create** under *API Key*. Copy the key into Shuffle ([docs/06](06-shuffle-workflow.md)).

| Default org | Create organisation | Add analyst |
|---|---|---|
| ![](../screenshots/03-thehive/04-default-organisation.png) | ![](../screenshots/03-thehive/05-create-organisation.png) | ![](../screenshots/03-thehive/06-add-analyst-user.png) |

| Add service user | Analyst user | Service user API key |
|---|---|---|
| ![](../screenshots/03-thehive/07-add-shuffle-service-user.png) | ![](../screenshots/03-thehive/08-analyst-user-details.png) | ![](../screenshots/03-thehive/09-service-user-api-key.png) |

> The API key is redacted in the screenshot. Treat it like a password. If it leaks, use **Revoke** / **Renew** on the user page.

Log in as the analyst to work alerts:

![Login as analyst](../screenshots/03-thehive/10-login-as-analyst.png)

## 4. Alerts coming from Shuffle

The first alert created by Shuffle, then the final enriched one (host, process, user, parent process, command line, MITRE, tags and observables):

![First alert from Shuffle](../screenshots/03-thehive/11-first-alert-from-shuffle.png)
![Alert list](../screenshots/03-thehive/12-alert-list-final.png)
![Enriched alert](../screenshots/03-thehive/13-alert-details-enriched.png)

## Notes

- TheHive is served over plain HTTP in this lab. For anything real, put it behind a TLS reverse proxy.
- Cassandra data lives in the `cassandra_data` volume. Back it up before upgrades.
