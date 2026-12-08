#!/usr/bin/env bash
# VM 4 log server 10.10.20.11: UFW rules. Run once as root on VM 4 log server 10.10.20.11 (Fedora): sudo bash firewall-vm4.sh
# Allows port 4721 only from VM 2 (backend, 10.10.20.10) and SSH from the VLAN. Everything else inbound is blocked.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "run as root: sudo bash $0" >&2; exit 1; }

dnf install -y ufw
systemctl disable --now firewalld || true   # Fedora ships firewalld; the spec requires UFW
systemctl enable --now ufw

ufw --force reset
ufw default deny incoming
ufw default allow outgoing
ufw allow from 10.10.20.0/24 to any port 22 proto tcp     # SSH from the VLAN only
ufw allow from 10.10.20.10 to any port 4721 proto tcp     # port 4721 only from VM 2 (backend, 10.10.20.10)
ufw --force enable
ufw status numbered
