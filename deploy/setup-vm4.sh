#!/usr/bin/env bash
# setup-vm4.sh - install and start the Critter Kingdom audit log server on VM 4
#
# Target: VM 4 (10.10.20.11), Fedora. Run once as root:
#   sudo bash setup-vm4.sh
#
# What it does:
#   1. installs node, npm and git with dnf
#   2. clones (or updates) epsite-logserve into /srv/epsite-logserve
#   3. creates .env from .env.example with a random LOG_TOKEN
#   4. runs the service as an unprivileged "logserve" user
#   5. installs and starts the systemd unit, then prints proof it is listening
#
# The LOG_TOKEN is printed ONCE at the end. Paste the same value into
# LOG_TOKEN= in the backend's .env on VM 2 and restart the backend,
# otherwise the backend's POST /logs calls get 401 Unauthorized.
set -euo pipefail

REPO_URL="https://github.com/it340-005-project/epsite-logserve.git"
APP_DIR="/srv/epsite-logserve"
SVC_USER="logserve"
UNIT="exotic-pets-logserve.service"
LOG_PORT="4721"

log() { printf '\n==> %s\n' "$*"; }

if [[ $EUID -ne 0 ]]; then
  echo "run this as root: sudo bash $0" >&2
  exit 1
fi

log "Installing packages (nodejs, npm, git, openssl)"
dnf install -y nodejs npm git openssl >/dev/null
node --version
npm --version

log "Creating service user ${SVC_USER}"
if ! id "${SVC_USER}" &>/dev/null; then
  useradd --system --home-dir "${APP_DIR}" --shell /sbin/nologin "${SVC_USER}"
fi

log "Fetching code into ${APP_DIR}"
if [[ -d "${APP_DIR}/.git" ]]; then
  git -C "${APP_DIR}" pull --ff-only
else
  git clone "${REPO_URL}" "${APP_DIR}"
fi

log "Installing node dependencies"
(cd "${APP_DIR}" && npm ci --omit=dev --no-audit --no-fund)

log "Writing .env"
TOKEN=""
if [[ -f "${APP_DIR}/.env" ]]; then
  echo ".env already exists, keeping it"
  TOKEN="$(grep -E '^LOG_TOKEN=' "${APP_DIR}/.env" | cut -d= -f2- | awk '{print $1}')"
else
  TOKEN="$(openssl rand -hex 16)"
  # strip the inline comments from .env.example and fill in the token
  sed -E 's/[[:space:]]+#.*$//' "${APP_DIR}/.env.example" \
    | sed -E "s|^LOG_TOKEN=.*|LOG_TOKEN=${TOKEN}|" \
    | grep -vE '^\s*(#|$)' > "${APP_DIR}/.env"
fi
mkdir -p "${APP_DIR}/logs"
chown -R "${SVC_USER}:${SVC_USER}" "${APP_DIR}"
chmod 600 "${APP_DIR}/.env"

log "Installing systemd unit"
install -m 644 "${APP_DIR}/${UNIT}" "/etc/systemd/system/${UNIT}"
# drop-in so we do not edit the unit file that lives in the repo
mkdir -p "/etc/systemd/system/${UNIT}.d"
cat > "/etc/systemd/system/${UNIT}.d/override.conf" <<CONF
[Service]
User=${SVC_USER}
Group=${SVC_USER}
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
ReadWritePaths=${APP_DIR}/logs
PrivateTmp=yes
CONF
systemctl daemon-reload
systemctl enable --now "${UNIT}"
sleep 2

log "Verification"
systemctl --no-pager --lines=5 status "${UNIT}" || true
echo
ss -tlnp | grep ":${LOG_PORT}" || echo "WARNING: nothing listening on ${LOG_PORT}"
echo
echo "Sending a test log line to localhost (expect HTTP 204):"
curl -s -o /dev/null -w 'HTTP %{http_code}\n' \
  -X POST "http://127.0.0.1:${LOG_PORT}/logs" \
  -H "Content-Type: application/json" \
  -H "X-Log-Token: ${TOKEN}" \
  -d "{\"who\":\"setup-vm4\",\"access\":\"write\",\"action\":\"install_check\",\"time\":\"$(date -u +%Y-%m-%dT%H:%M:%SZ)\"}"
echo "Last line of audit.log:"
tail -n 1 "${APP_DIR}/logs/audit.log" || true

cat <<MSG

------------------------------------------------------------------
Log server is installed. Token for VM 2 (backend .env, LOG_TOKEN=):

  ${TOKEN}

Do NOT paste this token into Discord or GitHub. Log file:
  ${APP_DIR}/logs/audit.log
Service:
  systemctl status ${UNIT}
  journalctl -u ${UNIT} -f
------------------------------------------------------------------
MSG
