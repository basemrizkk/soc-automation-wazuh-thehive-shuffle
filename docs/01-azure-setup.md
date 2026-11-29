# 01: Azure Setup

Two Ubuntu 24.04 VMs in the same region and virtual network host the SOC backend. The Windows 10 endpoint is a local VM and connects to Wazuh over the internet.

| VM | Role | Size | Resource group |
|---|---|---|---|
| `Wazuh-Server` | Wazuh manager, indexer, dashboard | Standard D2ds v4 (2 vCPU, 8 GiB) | `SOC-Lab-RG` |
| `TheHive-Server` | TheHive 5 + Cassandra in Docker | Standard D4s v4 (4 vCPU, 16 GiB) | `TheHive-Server_group` |

Region: **Spain Central** (Azure for Students subscription). OS: **Ubuntu Server 24.04 LTS**, SSH access with a password.

## Steps

1. Create both VMs with a **public IP** each. Both have a private address inside the same VNet (`vnet-spaincentral-1`).
2. Create the network security group (NSG) rules for each VM, listed below.
3. Connect over SSH from PowerShell (`ssh <user>@<public-ip>`).

![Wazuh VM overview](../screenshots/01-azure/01-wazuh-vm-overview.png)
![TheHive VM overview](../screenshots/01-azure/02-thehive-vm-overview.png)

## NSG inbound rules

**Wazuh-Server**

| Priority | Name | Port | Purpose |
|---|---|---|---|
| 300 | SSH | 22/TCP | Administration |
| 330 | HTTPS | 443/TCP | Wazuh dashboard |
| 340 | ufw01 | 1515/TCP | Agent enrollment (`authd`) |
| 350 | ufw02 | 1514/TCP | Agent events |
| 360 | shuffle | 55000/TCP | Wazuh API, called by Shuffle for Active Response |

![Wazuh NSG rules](../screenshots/01-azure/03-wazuh-nsg-inbound-rules.png)

**TheHive-Server**

| Priority | Name | Port | Purpose |
|---|---|---|---|
| 300 | SSH | 22/TCP | Administration |
| 310 | HTTP-TheHive | 9000/TCP | TheHive web UI and API (Shuffle creates alerts here) |

![TheHive NSG: allow 9000](../screenshots/01-azure/04-thehive-nsg-allow-9000.png)

## Notes

- Azure NSG rules are not enough on their own. Ubuntu's `ufw` also needs the ports opened (see [docs/02](02-wazuh-server.md)).
- The lab rules use source `Any` for simplicity. In a real deployment, restrict them to your own IPs and Shuffle's egress addresses.
- Stop (deallocate) the VMs when you are not using them to save credits. The public IPs may change after a deallocate unless they are static. If they do, update the agent address, the TheHive URL in Shuffle and the Wazuh URL in the Shuffle HTTP nodes.
