#!/usr/bin/env bash
# VM 2 backend 10.10.20.10: UFW rules. Run once as root on VM 2 backend 10.10.20.10 (Fedora): sudo bash firewall-vm2.sh
# Allows port 4193 only from VM 1 (nginx, 10.10.20.13) and SSH from the VLAN. Everything else inbound is blocked.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "run as root: sudo bash $0" >&2; exit 1; }

dnf install -y ufw
systemctl disable --now firewalld || true   # Fedora ships firewalld; the spec requires UFW
systemctl enable --now ufw

ufw --force reset
ufw default deny incoming
ufw default allow outgoing
ufw allow from 10.10.20.0/24 to any port 22 proto tcp     # SSH from the VLAN only
ufw allow from 10.10.20.13 to any port 4193 proto tcp     # port 4193 only from VM 1 (nginx, 10.10.20.13)
ufw --force enable
ufw status numbered
