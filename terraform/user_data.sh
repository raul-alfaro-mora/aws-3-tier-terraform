#!/bin/bash
# Runs once, as root, the first time the instance boots

# Install and start the web server
dnf install -y nginx
systemctl enable --now nginx

# IMDSv2: first ask for a temporary token...
TOKEN=$(curl -s -X PUT "http://169.254.169.254/latest/api/token" \
  -H "X-aws-ec2-metadata-token-ttl-seconds: 300")

# ...then use it to ask for the instance's own data
INSTANCE_ID=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" \
  http://169.254.169.254/latest/meta-data/instance-id)
AZ=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" \
  http://169.254.169.254/latest/meta-data/placement/availability-zone)

# Write the test page
cat > /usr/share/nginx/html/index.html <<EOF
<h1>3-tier test server</h1>
<p>Instance: $INSTANCE_ID</p>
<p>Availability Zone: $AZ</p>
EOF