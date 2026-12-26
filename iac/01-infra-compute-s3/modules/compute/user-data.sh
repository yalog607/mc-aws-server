#!/bin/bash
set -Eeuo pipefail
exec > >(tee -a /var/log/w3-bootstrap.log) 2>&1
trap 'echo "Bootstrap failed at line $LINENO" >&2' ERR
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y openjdk-25-jre-headless python3 python3-venv curl tar gzip util-linux
python3 -m venv /opt/awscli
/opt/awscli/bin/pip install awscli
ln -s /opt/awscli/bin/aws /usr/local/bin/aws
install -d -o ubuntu -g ubuntu -m 0755 /opt/minecraft /opt/minecraft-ops
install -d -o ubuntu -g ubuntu -m 0755 /var/log/minecraft-ops
java -version
aws --version
python3 --version
echo 'W3.5 base bootstrap completed; Minecraft is not installed.'
