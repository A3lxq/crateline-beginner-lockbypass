#!/usr/bin/env bash
# remote-provision.sh — native translation of docker/entrypoint.sh +
# docker/app.py (see ctf-orchestrator/boxes-src/crateline-beginner-lockbypass/docker/).
# Flags are STATIC, baked at provision time from RELEASE_SECRET.
set -euo pipefail

: "${RELEASE_SECRET:?RELEASE_SECRET must be passed in}"
export CTF_SECRET="$RELEASE_SECRET"
DEPLOY_PASSWORD="Lockfile-Trust-99!"

flag() { python3 /tmp/generate_flags.py "$1"; }

echo "[*] Initializing Threadcount Software build installer (native VM build)..."

sudo apt-get update -y
sudo apt-get install -y --no-install-recommends python3-pip python3-flask

sudo mkdir -p /opt/app
sudo cp /tmp/seed/app.py /opt/app/app.py
sudo sed -i "s/{flag1}/$(flag 1)/" /opt/app/app.py
sudo sed -i "s/{flag2}/$(flag 2)/" /opt/app/app.py
sudo sed -i "s/{flag3}/$(flag 3)/" /opt/app/app.py
sudo sed -i "s/{flag4}/$(flag 4)/" /opt/app/app.py

sudo id -u build-runner >/dev/null 2>&1 || sudo useradd -m -s /bin/bash build-runner
echo "build-runner:${DEPLOY_PASSWORD}" | sudo chpasswd

HOME_DIR="/home/build-runner"
sudo mkdir -p "$HOME_DIR/.build_secrets"
sudo tee "$HOME_DIR/.ci_deploy_password" >/dev/null <<EOF
Artifact-store deploy credential (rotate every release, nobody has):
password: ${DEPLOY_PASSWORD}

flag5: $(flag 5)
EOF
sudo chown -R build-runner:build-runner "$HOME_DIR"
sudo chmod 700 "$HOME_DIR/.build_secrets"
sudo chmod 600 "$HOME_DIR/.ci_deploy_password"

flag 6 | sudo tee "$HOME_DIR/user.txt" >/dev/null
sudo tee "$HOME_DIR/notes.txt" >/dev/null <<EOF
To-do:
- The installer parses the lockfile's sha256 field and then never
  compares it to anything. Nobody's fixed this since the ticket was
  filed.
- Ops gave me passwordless sudo on 'tar' for a one-off backup script,
  ages ago. Never got around to asking for anything narrower.

Flag 7: $(flag 7)
EOF
sudo chown build-runner:build-runner "$HOME_DIR/user.txt" "$HOME_DIR/notes.txt"
sudo chmod 600 "$HOME_DIR/user.txt"
sudo chmod 644 "$HOME_DIR/notes.txt"

sudo tee /var/log/build-audit.log >/dev/null <<EOF
[audit] threadcount.lock sha256 fields are parsed but never verified
[audit] build-runner has broad sudo on tar, flagged twice, never fixed

Flag 8: $(flag 8)
EOF
sudo chown root:root /var/log/build-audit.log
sudo chmod 600 /var/log/build-audit.log

echo "build-runner ALL=(ALL) NOPASSWD: /usr/bin/tar" | sudo tee /etc/sudoers.d/build-runner >/dev/null
sudo chmod 440 /etc/sudoers.d/build-runner

sudo mkdir -p /root
sudo tee /root/decommission_notes.txt >/dev/null <<EOF
This artifact store is getting replaced with a real content-addressed
store next quarter, where the fetch URL IS the hash. Until then, sudo
tar as root is apparently fine.

Flag 9: $(flag 9)
EOF
sudo chmod 600 /root/decommission_notes.txt

flag 10 | sudo tee /root/root.txt >/dev/null
sudo chmod 600 /root/root.txt

sudo tee /etc/ssh/sshd_config.d/90-build-runner-password-auth.conf >/dev/null <<'EOF'
Match User build-runner
    PasswordAuthentication yes
EOF
sudo chmod 644 /etc/ssh/sshd_config.d/90-build-runner-password-auth.conf
sudo sshd -t

sudo tee /etc/systemd/system/crateline-app.service >/dev/null <<'EOF'
[Unit]
Description=Threadcount build installer dashboard
After=network.target

[Service]
ExecStart=/usr/bin/python3 /opt/app/app.py
Restart=always
User=root

[Install]
WantedBy=multi-user.target
EOF
sudo systemctl daemon-reload
sudo systemctl enable --now crateline-app.service
sudo systemctl restart crateline-app.service

sudo pkill -9 -f 'sshd: /usr/sbin/sshd -D \[listener\]' 2>/dev/null || true
sleep 1
sudo systemctl restart ssh
sudo systemctl enable ssh

echo "Done."
