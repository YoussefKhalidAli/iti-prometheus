#!/bin/bash
# install_node_exporter.sh
# Run this on EVERY machine you want to monitor (other VM, other EC2, etc.)
# Usage: sudo bash install_node_exporter.sh

set -e

NODE_EXPORTER_VERSION="1.8.1"
NE_USER="node_exporter"

echo ">>> Updating system..."
apt-get update -y

echo ">>> Creating node_exporter user..."
if ! id -u $NE_USER >/dev/null 2>&1; then
    useradd --no-create-home --shell /bin/false $NE_USER
fi

echo ">>> Downloading Node Exporter v${NODE_EXPORTER_VERSION}..."
cd /tmp
wget -q "https://github.com/prometheus/node_exporter/releases/download/v${NODE_EXPORTER_VERSION}/node_exporter-${NODE_EXPORTER_VERSION}.linux-amd64.tar.gz"
tar -xzf "node_exporter-${NODE_EXPORTER_VERSION}.linux-amd64.tar.gz"
cd "node_exporter-${NODE_EXPORTER_VERSION}.linux-amd64"

echo ">>> Installing binary..."
cp node_exporter /usr/local/bin/
chown $NE_USER:$NE_USER /usr/local/bin/node_exporter

echo ">>> Creating systemd service..."
cat > /etc/systemd/system/node_exporter.service << EOF
[Unit]
Description=Node Exporter
Wants=network-online.target
After=network-online.target

[Service]
User=$NE_USER
Group=$NE_USER
Type=simple
ExecStart=/usr/local/bin/node_exporter --web.listen-address=0.0.0.0:9100

Restart=always

[Install]
WantedBy=multi-user.target
EOF

echo ">>> Starting Node Exporter..."
systemctl daemon-reload
systemctl enable node_exporter
systemctl restart node_exporter

sleep 2
systemctl status node_exporter --no-pager || true

THIS_IP=$(hostname -I | awk '{print $1}')

if systemctl is-active --quiet node_exporter; then
    echo ""
    echo "================================================="
    echo " Node Exporter installed and RUNNING!"
    echo " Metrics: http://${THIS_IP}:9100/metrics"
    echo " Don't forget to open port 9100 in your security group / firewall"
    echo " Add this target on your Prometheus server's prometheus.yml:"
    echo "   - targets: ['${THIS_IP}:9100']"
    echo "================================================="
else
    echo ""
    echo "================================================="
    echo " WARNING: Node Exporter did not start successfully."
    echo " Check logs with: sudo journalctl -u node_exporter -n 50 --no-pager"
    echo "================================================="
fi
