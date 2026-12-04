# epsite-logserve

Please make sure that this is running in 

`/srv/epsite-logserve`

inside of your VM. 

## Deploying on VM 4 (10.10.20.11)

Everything below is scripted in `deploy/setup-vm4.sh`. On a fresh Fedora VM 4, as root:

```bash
curl -fsSL https://raw.githubusercontent.com/it340-005-project/epsite-logserve/main/deploy/setup-vm4.sh -o setup-vm4.sh
sudo bash setup-vm4.sh
```

The script installs node and git, clones this repo to `/srv/epsite-logserve`, writes `.env`
with a random `LOG_TOKEN`, runs the service as a non-root `logserve` user, enables the
systemd unit and posts one test line to confirm the server answers on port 4721.

The script prints the `LOG_TOKEN` once at the end. Put the same value in the backend's
`.env` on VM 2 and restart the backend, or every audit POST will be rejected with 401.

Check it is working:

```bash
systemctl status exotic-pets-logserve
tail -f /srv/epsite-logserve/logs/audit.log
```

Firewall rules for VM 2, VM 3 and VM 4 live in `deploy/` as well (see `FIREWALL.md`).
