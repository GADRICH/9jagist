#!/bin/bash
# Deploy (or redeploy) the blog on the EC2 instance. Run as root:
#   sudo blog-deploy            # redeploy the ref in /etc/9jagist.env
#   sudo blog-deploy my-branch  # switch to another branch or tag
set -euo pipefail

SRC=/opt/9jagist/src
VENV=/opt/9jagist/venv
ENV_FILE=/etc/9jagist.env

# shellcheck source=/dev/null
source "$ENV_FILE"
REF="${1:-$APP_GIT_REF}"
sed -i "s|^APP_GIT_REF=.*|APP_GIT_REF=$REF|" "$ENV_FILE"

echo "==> Fetching $REF"
git -C "$SRC" fetch --depth 1 origin "$REF"
git -C "$SRC" checkout --force FETCH_HEAD

echo "==> Installing Python packages"
[ -d "$VENV" ] || python3.12 -m venv "$VENV"
"$VENV/bin/pip" install --quiet --upgrade pip
"$VENV/bin/pip" install --quiet -r "$SRC/app/requirements.txt"

echo "==> Installing service, nginx config and CLI"
install -m 0644 "$SRC/deploy/blog.service" /etc/systemd/system/blog.service
install -m 0644 "$SRC/deploy/nginx.conf" /etc/nginx/nginx.conf
install -m 0755 "$SRC/deploy/blog-cli" /usr/local/bin/blog-cli
install -m 0755 "$SRC/deploy/deploy.sh" /usr/local/bin/blog-deploy
nginx -t

echo "==> Preparing the database"
/usr/local/bin/blog-cli init-db

echo "==> Restarting"
systemctl daemon-reload
systemctl enable --now nginx blog
systemctl restart blog
systemctl reload nginx

sleep 2
curl -fsS http://127.0.0.1/healthz && echo
echo "==> Deployed $(git -C "$SRC" rev-parse --short HEAD) ($REF)"
