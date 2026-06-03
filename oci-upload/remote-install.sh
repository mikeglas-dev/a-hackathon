#!/usr/bin/env bash
set -euxo pipefail

export DEBIAN_FRONTEND=noninteractive
cloud-init status --wait || true
while fuser /var/lib/dpkg/lock-frontend >/dev/null 2>&1 || \
      fuser /var/lib/dpkg/lock >/dev/null 2>&1 || \
      fuser /var/lib/apt/lists/lock >/dev/null 2>&1; do
  sleep 5
done
apt-get update
debconf-set-selections <<'DEBCONF'
iptables-persistent iptables-persistent/autosave_v4 boolean true
iptables-persistent iptables-persistent/autosave_v6 boolean true
DEBCONF
apt-get install -y nginx certbot python3-certbot-nginx curl iptables-persistent

open_web_port() {
  local port="$1"
  if ! iptables -C INPUT -p tcp -m state --state NEW -m tcp --dport "$port" -j ACCEPT 2>/dev/null; then
    iptables -I INPUT -p tcp -m state --state NEW -m tcp --dport "$port" -j ACCEPT
  fi
}

open_web_port 80
open_web_port 443
netfilter-persistent save || true

mkdir -p /var/www/media-oracle
cp /tmp/media-oracle-upload/index.html /var/www/media-oracle/index.html
cp /tmp/media-oracle-upload/styles.css /var/www/media-oracle/styles.css
cp /tmp/media-oracle-upload/app.js /var/www/media-oracle/app.js
cp /tmp/media-oracle-upload/classic_sitcom_comfort_catalog.json /var/www/media-oracle/classic_sitcom_comfort_catalog.json
chown -R www-data:www-data /var/www/media-oracle

cp /tmp/media-oracle-upload/media-oracle.nginx /etc/nginx/sites-available/media-oracle
rm -f /etc/nginx/sites-enabled/default
ln -sf /etc/nginx/sites-available/media-oracle /etc/nginx/sites-enabled/media-oracle

cp /tmp/media-oracle-upload/enable-media-oracle-ssl /usr/local/sbin/enable-media-oracle-ssl
chmod 0755 /usr/local/sbin/enable-media-oracle-ssl
cp /tmp/media-oracle-upload/media-oracle-certbot.service /etc/systemd/system/media-oracle-certbot.service
cp /tmp/media-oracle-upload/media-oracle-certbot.timer /etc/systemd/system/media-oracle-certbot.timer

nginx -t
systemctl enable nginx
systemctl restart nginx
systemctl daemon-reload
systemctl enable --now media-oracle-certbot.timer