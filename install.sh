#!/bin/bash
# Setup script for GL-MT3000 custom web panel
# Usage: ./install.sh <router-ip>

if [ -z "$1" ]; then
    echo "Usage: ./install.sh <router-ip>"
    exit 1
fi

ROUTER_IP=$1
SSH_CMD="ssh -i ~/.ssh/id_gli-custom-router -O -o StrictHostKeyChecking=no root@$ROUTER_IP"
SCP_CMD="scp -O -i ~/.ssh/id_gli-custom-router"

echo "### 1. Generating SSH key"
ssh-keygen -t ed25519 -f ~/.ssh/id_gli-custom-router -C "gl-mt3000-admin" -N ""
ssh-copy-id -i ~/.ssh/id_gli-custom-router.pub root@$ROUTER_IP

echo "### 2. Disabling password SSH"
$SSH_CMD "uci set dropbear.main.PasswordAuth='off'; uci set dropbear.main.RootPasswordAuth='off'; uci commit dropbear; /etc/init.d/dropbear restart"

echo "### 3. Setting Firewall rules"
$SSH_CMD "uci add firewall rule; \
uci set firewall.@rule[-1].name='Block-WebUI-LAN'; \
uci set firewall.@rule[-1].src='lan'; \
uci set firewall.@rule[-1].dest_port='443 8080 8443'; \
uci set firewall.@rule[-1].proto='tcp'; \
uci set firewall.@rule[-1].target='REJECT'; \
uci commit firewall; /etc/init.d/firewall restart"

echo "### 4. Configuring Nginx and deploying UI"
$SSH_CMD "sed -i 's/listen 80;/listen 127.0.0.1:80;/g; s/listen \[::\]:80;/listen [::1]:80;/g' /etc/nginx/conf.d/gl.conf"
# Add user-panel config
cat << 'EOF' > /tmp/user-panel.conf
server {
    listen 80;
    listen [::]:80;
    root /www/user-panel;
    index index.html;
    location /cgi-bin/ {
        fastcgi_pass unix:/var/run/fcgiwrap.socket;
        include fastcgi_params;
        fastcgi_param SCRIPT_FILENAME /www/user-panel$fastcgi_script_name;
        fastcgi_param DOCUMENT_ROOT /www/user-panel;
    }
}
EOF
$SCP_CMD /tmp/user-panel.conf root@$ROUTER_IP:/etc/nginx/conf.d/user-panel.conf
$SSH_CMD "mkdir -p /www/user-panel/cgi-bin"

# Deploy files from src/
$SCP_CMD src/index.html root@$ROUTER_IP:/www/user-panel/index.html
$SCP_CMD src/cgi-bin/* root@$ROUTER_IP:/www/user-panel/cgi-bin/

$SSH_CMD "chmod +x /www/user-panel/cgi-bin/*.sh; nginx -t && /etc/init.d/nginx restart"

echo "Done. Admin Panel is now at: http://localhost:8080 (via ssh -L 8080:127.0.0.1:80 ...)"
