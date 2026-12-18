#!/usr/bin/env bash
# Prepares one Open Book server, staging or production (#6), for Kamal to deploy to.
# Written for a fresh Oracle VM.Standard.E2.1.Micro running Canonical Ubuntu 24.04. It's safe to run
# again: every step checks before it changes anything. Adapted from ChaosDesk's deploy/setup.sh.
#
# Run it as root, from your Mac:
#   scp script/server-setup.sh open-book-staging:
#   ssh -t open-book-staging "sudo SERVER_HOSTNAME=open-book-staging-vnic \
#     DEPLOY_PUBKEY='$(cat ~/.ssh/openbook_deploy.pub)' bash server-setup.sh"
#
# Settings, as environment variables:
#   SERVER_HOSTNAME  required: open-book-staging-vnic or open-book-production-vnic, the same as the
#                    VNIC's hostname label in the Oracle console
#   DEPLOY_PUBKEY    required: the public half of the deploy key Kamal logs in with, one line
#   ADMIN_USER       the admin account that must keep working (default: ubuntu)
#   SWAP_SIZE        size of the swap file (default: 2G)
set -euo pipefail

ADMIN_USER="${ADMIN_USER:-ubuntu}"
SWAP_SIZE="${SWAP_SIZE:-2G}"
DEPLOY_USER=deploy

log() { printf '==> %s\n' "$*"; }
die() {
  printf 'Error: %s\n' "$*" >&2
  exit 1
}

# --- Checks before changing anything ------------------------------------------------------------

[ "$(id -u)" -eq 0 ] || die "run this as root (sudo)"
case "${SERVER_HOSTNAME:-}" in
  open-book-staging-vnic | open-book-production-vnic) ;;
  *) die "SERVER_HOSTNAME must be open-book-staging-vnic or open-book-production-vnic" ;;
esac
[ -n "${DEPLOY_PUBKEY:-}" ] || die "DEPLOY_PUBKEY must be set to the deploy key's public half"
case "$DEPLOY_PUBKEY" in
  ssh-ed25519\ * | ssh-rsa\ * | ecdsa-sha2-*) ;;
  *) die "DEPLOY_PUBKEY doesn't look like an SSH public key" ;;
esac

# SSH logins are tightened below, so make sure the admin account can still get in by key first.
admin_home="$(getent passwd "$ADMIN_USER" | cut -d: -f6)" || die "user $ADMIN_USER doesn't exist"
[ -s "$admin_home/.ssh/authorized_keys" ] || die "$ADMIN_USER has no authorized_keys; refusing to change SSH settings"

export DEBIAN_FRONTEND=noninteractive

# --- 1. Hostname --------------------------------------------------------------------------------
# Oracle's image lets cloud-init set the hostname and /etc/hosts from the instance's metadata on
# every boot. Turn that off, so the name set here survives a reboot. The name matches the VNIC's
# hostname label in the Oracle console, so Oracle's internal DNS name agrees.

log "Checking the hostname"
# cloud-init reads cloud.cfg.d in name order and the last file to set an option wins. Oracle's
# 99-oracle-compute-infra-datasource.cfg sets manage_etc_hosts: localhost, so this file's name has
# to sort after it: hence "zz".
cloud_cfg=/etc/cloud/cloud.cfg.d/99-zz-open-book-hostname.cfg
cloud_want='# Open Book (#6): server-setup.sh sets the hostname and /etc/hosts; cloud-init leaves them alone.
preserve_hostname: true
manage_etc_hosts: false'
if [ -d /etc/cloud/cloud.cfg.d ] && [ "$(cat "$cloud_cfg" 2>/dev/null)" != "$cloud_want" ]; then
  printf '%s\n' "$cloud_want" >"$cloud_cfg"
  log "cloud-init told to leave the hostname alone"
fi
# An earlier version of this script used a name that sorted before Oracle's file.
rm -f /etc/cloud/cloud.cfg.d/99-open-book-hostname.cfg
if [ "$(hostnamectl --static)" != "$SERVER_HOSTNAME" ]; then
  hostnamectl set-hostname "$SERVER_HOSTNAME"
  log "Hostname set to $SERVER_HOSTNAME"
fi
# The usual Debian line for the machine's own name, so tools like sudo can look it up. Rewritten
# whenever any other 127.0.1.1 line is there too, such as one cloud-init wrote for an old name.
hosts_line="127.0.1.1	$SERVER_HOSTNAME"
if [ "$(grep '^127\.0\.1\.1[[:space:]]' /etc/hosts || true)" != "$hosts_line" ]; then
  tmp="$(mktemp)"
  grep -v '^127\.0\.1\.1[[:space:]]' /etc/hosts >"$tmp" || true
  printf '%s\n' "$hosts_line" >>"$tmp"
  cat "$tmp" >/etc/hosts # cat, not mv, keeps the file's owner and mode
  rm -f "$tmp"
  log "/etc/hosts updated"
fi

# --- 2. Packages and automatic security updates -------------------------------------------------

log "Updating packages"
# Installing iptables-persistent would otherwise offer to save the live rules. They're edited in
# the file below instead, so it must not.
debconf-set-selections <<'EOF'
iptables-persistent iptables-persistent/autosave_v4 boolean false
iptables-persistent iptables-persistent/autosave_v6 boolean false
EOF
apt-get update -q
# --with-new-pkgs: a new kernel arrives as new packages, which a plain upgrade holds back. It still
# never removes anything.
apt-get upgrade -y -q --with-new-pkgs
# Oracle's image already has all of these; then this changes nothing.
apt-get install -y -q unattended-upgrades iptables-persistent ca-certificates curl

log "Checking automatic security updates"
auto=/etc/apt/apt.conf.d/20auto-upgrades
if ! grep -q 'Update-Package-Lists "1"' "$auto" 2>/dev/null || ! grep -q 'Unattended-Upgrade "1"' "$auto" 2>/dev/null; then
  printf 'APT::Periodic::Update-Package-Lists "1";\nAPT::Periodic::Unattended-Upgrade "1";\n' >"$auto"
  log "Turned on automatic security updates"
fi
systemctl enable --now unattended-upgrades >/dev/null 2>&1
# Automatic reboots stay off (Ubuntu's default; decided Dec 18). A kernel update waits for a reboot
# by hand: the server shows /var/run/reboot-required when one is needed.

# --- 3. rpcbind ---------------------------------------------------------------------------------
# Only NFS needs it, and nothing here uses NFS. Masked rather than removed: nfs-common depends on
# it, and unmasking undoes this.

log "Checking rpcbind"
for unit in rpcbind.socket rpcbind.service; do
  if systemctl list-unit-files "$unit" --no-legend | grep -q . && [ "$(systemctl is-enabled "$unit" 2>/dev/null)" != masked ]; then
    systemctl mask --now "$unit" >/dev/null 2>&1
    log "$unit stopped and masked"
  fi
done

# --- 4. Swap ------------------------------------------------------------------------------------
# The micro has 1 GB of memory. Ubuntu's default swappiness (60) is kept, so idle memory can move
# to swap and leave room for the app.

log "Checking swap"
if ! swapon --show=NAME --noheadings | grep -qx /swapfile; then
  if [ ! -f /swapfile ]; then
    fallocate -l "$SWAP_SIZE" /swapfile
    chmod 600 /swapfile
    mkswap /swapfile >/dev/null
  fi
  swapon /swapfile
  log "Swap on: /swapfile ($SWAP_SIZE)"
fi
grep -q '^/swapfile ' /etc/fstab || echo '/swapfile none swap sw 0 0' >>/etc/fstab

# --- 5. Firewall, before Docker ------------------------------------------------------------------
# Oracle's image ends INPUT with a REJECT and restores /etc/iptables/rules.v4 at boot. The web
# ports are added above that REJECT, in the file and in the live rules. The live rules are never
# saved to the file (netfilter-persistent save): once Docker runs, that would also save Docker's
# own rules, which then come back at boot before Docker does.

log "Checking the firewall"
rules=/etc/iptables/rules.v4
reject='-A INPUT -j REJECT --reject-with icmp-host-prohibited'
[ -f "$rules" ] || die "$rules not found: this doesn't look like Oracle's Ubuntu image"
grep -qxF -- "$reject" "$rules" || die "Oracle's INPUT REJECT rule isn't in $rules; check the firewall by hand"

for port in 80 443; do
  rule="-A INPUT -p tcp -m state --state NEW -m tcp --dport $port -j ACCEPT"
  if ! grep -qxF -- "$rule" "$rules"; then
    tmp="$(mktemp)"
    awk -v rule="$rule" -v reject="$reject" '$0 == reject && !done { print rule; done = 1 } { print }' "$rules" >"$tmp"
    cat "$tmp" >"$rules" # cat, not mv, keeps the file's owner and mode
    rm -f "$tmp"
    log "Port $port added to $rules"
  fi
  if ! iptables -C INPUT -p tcp -m state --state NEW -m tcp --dport "$port" -j ACCEPT 2>/dev/null; then
    position="$(iptables -L INPUT --line-numbers -n | awk '$2 == "REJECT" { print $1; exit }')"
    [ -n "$position" ] || die "no REJECT rule in the live INPUT chain; check the firewall by hand"
    iptables -I INPUT "$position" -p tcp -m state --state NEW -m tcp --dport "$port" -j ACCEPT
    log "Port $port opened in the live rules"
  fi
done

# --- 6. Docker ----------------------------------------------------------------------------------
# Installed from Docker's own apt repository, as in Docker's Ubuntu install guide. Kamal finds it
# installed and skips its own install, which would need sudo.

log "Checking Docker"
docker_was_installed=""
command -v docker >/dev/null && docker_was_installed=1

# Rotate container logs. Docker's default log driver keeps them forever, which fills the disk.
daemon_json='{
  "log-driver": "json-file",
  "log-opts": { "max-size": "10m", "max-file": "3" }
}'
daemon_changed=""
mkdir -p /etc/docker
if [ "$(cat /etc/docker/daemon.json 2>/dev/null)" != "$daemon_json" ]; then
  printf '%s\n' "$daemon_json" >/etc/docker/daemon.json
  daemon_changed=1
fi

if [ ! -f /etc/apt/sources.list.d/docker.sources ]; then
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
  chmod a+r /etc/apt/keyrings/docker.asc
  # shellcheck source=/dev/null  # /etc/os-release exists only on the server
  cat >/etc/apt/sources.list.d/docker.sources <<EOF
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF
  apt-get update -q
fi
apt-get install -y -q docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
systemctl enable --now docker >/dev/null 2>&1
if [ -n "$daemon_changed" ] && [ -n "$docker_was_installed" ]; then
  log "Docker's settings changed; restarting Docker"
  systemctl restart docker
fi

# --- 7. The deploy user and SSH -----------------------------------------------------------------
# Kamal logs in as this user. It has no sudo, but it's in the docker group, which is effectively
# root on this server. What it adds is a key of its own, separate from the admin key.

log "Checking the $DEPLOY_USER user"
id "$DEPLOY_USER" >/dev/null 2>&1 || useradd --create-home --shell /bin/bash "$DEPLOY_USER"
usermod -aG docker "$DEPLOY_USER"
deploy_home="$(getent passwd "$DEPLOY_USER" | cut -d: -f6)"
install -d -m 700 -o "$DEPLOY_USER" -g "$DEPLOY_USER" "$deploy_home/.ssh"
# Only the deploy key, replaced on every run, so a rotated key takes effect here.
printf '%s\n' "$DEPLOY_PUBKEY" >"$deploy_home/.ssh/authorized_keys"
chown "$DEPLOY_USER:$DEPLOY_USER" "$deploy_home/.ssh/authorized_keys"
chmod 600 "$deploy_home/.ssh/authorized_keys"

log "Checking SSH settings"
# sshd keeps the first value it reads for each setting, and reads sshd_config.d/*.conf in name
# order, so this 10- file wins over the image's 60-cloudimg-settings.conf. Oracle's image already
# turns passwords off; root login with a key was still allowed.
sshd_conf=/etc/ssh/sshd_config.d/10-open-book.conf
sshd_want='# Open Book (#6): keys only, and no root login.
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no'
if [ "$(cat "$sshd_conf" 2>/dev/null)" != "$sshd_want" ]; then
  printf '%s\n' "$sshd_want" >"$sshd_conf"
  sshd -t || die "sshd rejected its config; $sshd_conf was written but sshd wasn't reloaded"
  systemctl try-reload-or-restart ssh
  log "SSH: root login off"
fi

log "Setup done."
cat <<EOF

Still by hand, if not done yet:
  - The VCN's security list in the Oracle console: allow TCP 80 and 443 in.
  - Check the deploy user can log in: ssh -i ~/.ssh/openbook_deploy $DEPLOY_USER@<server> docker ps
EOF
