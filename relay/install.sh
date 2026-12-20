#!/bin/bash
# Hazel relay: one-command install for an Ubuntu server (Oracle Cloud Always Free or any VPS).
set -e
exec > >(sudo tee -a /var/log/hazel-relay-install.log) 2>&1
echo "Installing the Hazel relay. This takes about 2 to 5 minutes..."
export DEBIAN_FRONTEND=noninteractive
# a fresh server runs its own updates first: wait for them instead of failing
APT="sudo -E apt-get -o DPkg::Lock::Timeout=1200 -y -q"
for i in 1 2 3; do $APT update >/dev/null && break || sleep 20; done
$APT install curl ca-certificates >/dev/null
if ! command -v node >/dev/null || [ "$(node -p 'process.versions.node.split(".")[0]')" -lt 20 ]; then
  curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash - >/dev/null
  $APT install nodejs >/dev/null
fi
sudo mkdir -p /opt/hazel-relay
BASE=https://raw.githubusercontent.com/charlesjackson5478-code/hazel-releases/main/relay
sudo curl -fsSL $BASE/server.js -o /opt/hazel-relay/server.js
sudo curl -fsSL $BASE/package.json -o /opt/hazel-relay/package.json
if [ -n "$RELAY_SEED" ]; then echo "{\"seed\":\"$RELAY_SEED\"}" | sudo tee /opt/hazel-relay/relay-key.json >/dev/null; sudo chmod 600 /opt/hazel-relay/relay-key.json; fi
cd /opt/hazel-relay
for i in 1 2 3; do sudo npm install --omit=dev --no-audit --no-fund --silent && break || sleep 15; done
# open the network ports the relay uses (Ubuntu images on Oracle block them by default)
if command -v iptables >/dev/null; then
  sudo iptables -I INPUT -p udp -j ACCEPT || true
  echo iptables-persistent iptables-persistent/autosave_v4 boolean true | sudo debconf-set-selections
  echo iptables-persistent iptables-persistent/autosave_v6 boolean true | sudo debconf-set-selections
  $APT install iptables-persistent >/dev/null 2>&1 || true
  sudo netfilter-persistent save >/dev/null 2>&1 || true
fi
sudo tee /etc/systemd/system/hazel-relay.service >/dev/null <<UNIT
[Unit]
Description=Hazel relay
After=network-online.target
[Service]
WorkingDirectory=/opt/hazel-relay
ExecStart=/usr/bin/node /opt/hazel-relay/server.js
Restart=always
RestartSec=5
[Install]
WantedBy=multi-user.target
UNIT
sudo systemctl daemon-reload
sudo systemctl enable --now hazel-relay >/dev/null
sleep 8
echo ""
echo "================================================================"
echo "Your relay key:"
cd /opt/hazel-relay && sudo node server.js --key
echo "================================================================"
echo "Copy the long line above (64 letters and numbers) and send it to Claude,"
echo "or paste it into Hazel > Control centre > Relay server > Save."
