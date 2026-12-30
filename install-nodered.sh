#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Script Instalasi Node-RED untuk VPS (Ubuntu / Debian)
# Menjalankan Node-RED sebagai systemd service dengan dedicated user.
# ==============================================================================

NODE_MAJOR="${NODE_MAJOR:-22}"
NODERED_USER="${NODERED_USER:-nodered}"
NODERED_HOME="/home/${NODERED_USER}"
NODERED_DIR="${NODERED_HOME}/.node-red"
NODERED_PORT="${NODERED_PORT:-1880}"
SERVICE_NAME="nodered"

echo "==> Memulai instalasi Node-RED..."

# 1. Pastikan dijalankan sebagai root / sudo
if [[ "${EUID}" -ne 0 ]]; then
  echo "Error: Jalankan script ini dengan sudo. Contoh: sudo bash $0"
  exit 1
fi

# 2. Pastikan OS berbasis Debian/Ubuntu
if ! command -v apt-get >/dev/null 2>&1; then
  echo "Error: Script ini hanya mendukung OS berbasis Debian/Ubuntu (apt-get)."
  exit 1
fi

# 3. Update paket & install dependensi dasar
echo "==> Mengupdate paket dan menginstall dependensi..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y curl git build-essential ca-certificates gnupg

# 4. Install Node.js LTS jika belum terinstall atau versinya < 18
NEED_NODE=1
if command -v node >/dev/null 2>&1; then
  CURRENT_NODE_MAJOR="$(node -v | sed -E 's/^v([0-9]+).*/\1/')"
  if [[ "${CURRENT_NODE_MAJOR}" -ge 18 ]]; then
    echo "==> Node.js v${CURRENT_NODE_MAJOR} sudah terinstall, dilewati."
    NEED_NODE=0
  fi
fi

if [[ "${NEED_NODE}" -eq 1 ]]; then
  echo "==> Menginstall Node.js ${NODE_MAJOR}.x LTS..."
  mkdir -p /etc/apt/keyrings
  curl -fsSL "https://deb.nodesource.com/setup_${NODE_MAJOR}.x" | bash -
  apt-get install -y nodejs
fi

echo "==> Versi Node.js: $(node -v)"
echo "==> Versi npm:     $(npm -v)"

# 5. Buat dedicated user non-root untuk keamanan
if ! id -u "${NODERED_USER}" >/dev/null 2>&1; then
  echo "==> Membuat user '${NODERED_USER}'..."
  useradd -m -s /bin/bash "${NODERED_USER}"
else
  echo "==> User '${NODERED_USER}' sudah ada."
fi

# 6. Install Node-RED secara global
echo "==> Menginstall Node-RED..."
npm install -g --unsafe-perm node-red

# 7. Siapkan direktori data Node-RED
mkdir -p "${NODERED_DIR}"
chown -R "${NODERED_USER}:${NODERED_USER}" "${NODERED_DIR}"

# 8. Buat systemd service agar Node-RED berjalan di background & auto-start
NODE_RED_BIN="$(command -v node-red)"
SERVICE_FILE="/etc/systemd/system/${SERVICE_NAME}.service"

echo "==> Membuat systemd service di ${SERVICE_FILE}..."
cat > "${SERVICE_FILE}" <<EOF
[Unit]
Description=Node-RED graphical event wiring tool
Wants=network.target
After=network-online.target

[Service]
Type=simple
User=${NODERED_USER}
Group=${NODERED_USER}
WorkingDirectory=${NODERED_HOME}
Environment="NODE_OPTIONS=--max_old_space_size=512"
ExecStart=${NODE_RED_BIN} --userDir ${NODERED_DIR} --port ${NODERED_PORT}
Restart=on-failure
RestartSec=10
KillSignal=SIGINT
SyslogIdentifier=nodered

[Install]
WantedBy=multi-user.target
EOF

# 9. Reload systemd, enable & start service
echo "==> Menjalankan dan mengaktifkan service ${SERVICE_NAME}..."
systemctl daemon-reload
systemctl enable "${SERVICE_NAME}"
systemctl restart "${SERVICE_NAME}"

# 10. Info firewall UFW (tidak langsung membuka port demi keamanan)
if command -v ufw >/dev/null 2>&1 && ufw status | grep -q "Status: active"; then
  echo ""
  echo "Catatan UFW aktif:"
  echo "  Untuk akses langsung (kurang disarankan di produksi tanpa password/SSL):"
  echo "    sudo ufw allow ${NODERED_PORT}/tcp"
  echo "  Disarankan: gunakan reverse proxy (Nginx/Caddy) + SSL (HTTPS)."
fi

echo ""
echo "=================================================================="
echo " Instalasi Node-RED selesai!"
echo "=================================================================="
echo " Status service : sudo systemctl status ${SERVICE_NAME}"
echo " Lihat log      : sudo journalctl -u ${SERVICE_NAME} -f"
echo " Restart        : sudo systemctl restart ${SERVICE_NAME}"
echo " Direktori data : ${NODERED_DIR}"
echo " Akses default  : http://<IP_VPS>:${NODERED_PORT}"
echo ""
echo " PENTING (Keamanan):"
echo " Jangan biarkan editor Node-RED terbuka tanpa autentikasi!"
echo " 1. Buat hash password:"
echo "      node-red admin hash-pw"
echo " 2. Aktifkan 'adminAuth' di:"
echo "      ${NODERED_DIR}/settings.js"
echo " 3. Restart service:"
echo "      sudo systemctl restart ${SERVICE_NAME}"
echo "=================================================================="
