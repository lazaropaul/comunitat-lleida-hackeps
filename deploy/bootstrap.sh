#!/bin/sh
# One-time setup of a fresh Ubuntu server (for example on Clouding.io). Run as root:
#
#   ssh root@SERVER_IP 'sh -s' < deploy/bootstrap.sh "ssh-ed25519 AAAA... github-deploy"
#
# The argument is the PUBLIC key that GitHub Actions will use. Safe to run again.
# After this, every push to main deploys automatically (see docs/deployment.md).
set -eu

DEPLOY_PUBLIC_KEY="${1:?Pass the deploy public key as the first argument}"
APP_DIR=/opt/lleida

echo "==> Updating packages and enabling automatic security updates"
export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get upgrade -yq
apt-get install -yq curl ufw unattended-upgrades
dpkg-reconfigure -fnoninteractive unattended-upgrades

echo "==> Installing Docker"
if ! command -v docker >/dev/null 2>&1; then
    curl -fsSL https://get.docker.com | sh
fi
systemctl enable --now docker

echo "==> Creating the 'deploy' user for GitHub Actions"
if ! id deploy >/dev/null 2>&1; then
    useradd --create-home --shell /bin/bash deploy
fi
# Note: membership of the docker group is equivalent to root on this machine.
# Keep the private key only in GitHub secrets.
usermod -aG docker deploy
install -d -m 700 -o deploy -g deploy /home/deploy/.ssh
grep -qxF "$DEPLOY_PUBLIC_KEY" /home/deploy/.ssh/authorized_keys 2>/dev/null ||
    echo "$DEPLOY_PUBLIC_KEY" >> /home/deploy/.ssh/authorized_keys
chown deploy:deploy /home/deploy/.ssh/authorized_keys
chmod 600 /home/deploy/.ssh/authorized_keys

echo "==> Preparing $APP_DIR"
install -d -o deploy -g deploy "$APP_DIR"
# The API container runs as uid 1000 and writes photos here.
install -d -o 1000 -g 1000 "$APP_DIR/media"

echo "==> Firewall: SSH, HTTP and HTTPS only"
ufw allow OpenSSH
ufw allow 80/tcp
ufw allow 443/tcp
ufw allow 443/udp
ufw --force enable

echo "==> Done. Add the GitHub secrets and push to main to deploy."
