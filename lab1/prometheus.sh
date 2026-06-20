#!/bin/bash
# install_prometheus.sh
# Run this on the machine that will be your Prometheus SERVER
# Usage: sudo bash install_prometheus.sh

set -e

PROM_VERSION="2.53.0"
PROM_USER="prometheus"
INSTALL_DIR="/etc/prometheus"
DATA_DIR="/var/lib/prometheus"

echo ">>> Updating system..."
apt-get update -y

echo ">>> Creating prometheus user..."
if ! id -u $PROM_USER >/dev/null 2>&1; then
    useradd --no-create-home --shell /bin/false $PROM_USER
fi

echo ">>> Creating directories..."
mkdir -p $INSTALL_DIR $DATA_DIR

echo ">>> Downloading Prometheus v${PROM_VERSION}..."
cd /tmp
wget -q "https://github.com/prometheus/prometheus/releases/download/v${PROM_VERSION}/prometheus-${PROM_VERSION}.linux-amd64.tar.gz"
tar -xzf "prometheus-${PROM_VERSION}.linux-amd64.tar.gz"
cd "prometheus-${PROM_VERSION}.linux-amd64"

echo ">>> Installing binaries..."
cp prometheus /usr/local/bin/
cp promtool /usr/local/bin/
chown $PROM_USER:$PROM_USER /usr/local/bin/prometheus /usr/local/bin/promtool

echo ">>> Installing console files..."
cp -r consoles $INSTALL_DIR/
cp -r console_libraries $INSTALL_DIR/
chown -R $PROM_USER:$PROM_USER $INSTALL_DIR

echo ">>> Writing default prometheus.yml config..."
cat > $INSTALL_DIR/prometheus.yml << 'EOF'
global:
  scrape_interval: 15s
  evaluation_interval: 15s

scrape_configs:
  - job_name: 'prometheus'
    static_configs:
      - targets: ['localhost:9090']

  # Add Node Exporter targets here as you bring machines online
  # - job_name: 'node_exporter'
  #   static_configs:
  #     - targets: ['VM_IP:9100', 'EC2_IP:9100']

  # Add your python app target here
  # - job_name: 'python_app'
  #   static_configs:
  #     - targets: ['PYTHON_APP_IP:5000']
EOF

chown -R $PROM_USER:$PROM_USER $DATA_DIR $INSTALL_DIR

echo ">>> Creating systemd service..."

cat > /etc/systemd/system/prometheus.service << EOF
[Unit]
Description=Prometheus
Wants=network-online.target
After=network-online.target

[Service]
User=$PROM_USER
Group=$PROM_USER
Type=simple
ExecStart=/usr/local/bin/prometheus --config.file=$INSTALL_DIR/prometheus.yml --storage.tsdb.path=$DATA_DIR --web.console.templates=$INSTALL_DIR/consoles --web.console.libraries=$INSTALL_DIR/console_libraries --web.listen-address=0.0.0.0:9090
Restart=always

[Install]
WantedBy=multi-user.target
EOF

echo ">>> Starting Prometheus..."
systemctl daemon-reload
systemctl enable prometheus
systemctl restart prometheus

sleep 2
systemctl status prometheus --no-pager || true

if systemctl is-active --quiet prometheus; then
    THIS_IP=$(hostname -I | awk '{print $1}')
    echo ""
    echo "================================================="
    echo " Prometheus installed and RUNNING!"
    echo " Config file: $INSTALL_DIR/prometheus.yml"
    echo " UI: http://${THIS_IP}:9090"
    echo " Don't forget to open port 9090 in your security group / firewall"
    echo "================================================="
else
    echo ""
    echo "================================================="
    echo " WARNING: Prometheus did not start successfully."
    echo " Check logs with: sudo journalctl -u prometheus -n 50 --no-pager"
    echo "================================================="
fi
