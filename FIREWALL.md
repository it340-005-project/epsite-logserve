# Inter-VM firewall rules (UFW)

All four VMs sit on the private VLAN 10.10.20.0/24 inside Proxmox. UFW on each VM
defaults to **deny all incoming**, then opens exactly one service port to exactly one
source. Only VM 1 is ever reached by a user; VM 2, VM 3 and VM 4 are reachable only
from the single machine that needs them (least privilege). If VM 1 were compromised
it still could not open a connection to the database or the log server.

The VMs run Fedora, which ships firewalld. The project spec names UFW, so each script
installs UFW, disables firewalld, and applies the rules below.

| VM | IP | Service / port | Allowed source | Script |
|----|----|----------------|----------------|--------|
| VM 1 frontend | 10.10.20.13 | nginx 4187 | users (LAN) | n/a: public-facing |
| VM 2 backend | 10.10.20.10 | Express 4193 | VM 1 only (10.10.20.13) | `deploy/firewall-vm2.sh` |
| VM 3 database | 10.10.20.12 | MySQL 3617 | VM 2 only (10.10.20.10) | `deploy/firewall-vm3.sh` |
| VM 4 log server | 10.10.20.11 | logserve 4721 | VM 2 only (10.10.20.10) | `deploy/firewall-vm4.sh` |

Every VM also allows SSH (port 22) from the VLAN so the admin is never locked out.
Outgoing traffic is allowed, which is what lets VM 2 reach VM 3 and VM 4.

## Apply

On each VM, as root:

```bash
sudo bash deploy/firewall-vm2.sh   # on VM 2
sudo bash deploy/firewall-vm3.sh   # on VM 3
sudo bash deploy/firewall-vm4.sh   # on VM 4
```

Each script ends with `ufw status numbered`; that output is the proof for Trello.

## Verify

```bash
# from VM 1: backend answers, database and log server are unreachable
curl -s -o /dev/null -w '%{http_code}\n' http://10.10.20.10:4193/        # 200/404 = reachable
curl -m 3 http://10.10.20.12:3617/ ; echo "exit $?"                        # 28 = blocked (timeout)
curl -m 3 http://10.10.20.11:4721/ ; echo "exit $?"                        # 28 = blocked (timeout)

# from VM 2: database and log server answer
curl -m 3 http://10.10.20.12:3617/ ; echo "exit $?"                        # not 28 = reachable
curl -s -o /dev/null -w '%{http_code}\n' http://10.10.20.11:4721/logs      # 404 = reachable

# on VM 4: audit lines arrive after someone logs in on the site
tail -f /srv/epsite-logserve/logs/audit.log
```
