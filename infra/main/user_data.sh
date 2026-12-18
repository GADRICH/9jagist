#!/bin/bash
# Runs once, as root, on the instance's first boot.
# Phase 2: serve a test page with nginx. The Flask blog replaces it in Phase 3.
set -euxo pipefail

dnf install -y nginx

# Read instance details from the metadata service (IMDSv2 needs a token).
TOKEN=$(curl -sX PUT http://169.254.169.254/latest/api/token -H "X-aws-ec2-metadata-token-ttl-seconds: 300")
meta() { curl -s -H "X-aws-ec2-metadata-token: $TOKEN" "http://169.254.169.254/latest/meta-data/$1"; }
INSTANCE_ID=$(meta instance-id)
AZ=$(meta placement/availability-zone)
TYPE=$(meta instance-type)

cat > /usr/share/nginx/html/index.html <<HTML
<!doctype html>
<html lang="en">
<head><meta charset="utf-8"><title>9jagist</title></head>
<body style="font-family: sans-serif; max-width: 40rem; margin: 4rem auto;">
  <h1>9jagist is alive</h1>
  <p>Served by nginx on EC2 instance <code>$INSTANCE_ID</code> ($TYPE) in <code>$AZ</code>.</p>
  <p>Phase 2 of the AWS learning blog. The real blog arrives in Phase 3.</p>
</body>
</html>
HTML

systemctl enable --now nginx
