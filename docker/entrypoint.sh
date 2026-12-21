#!/bin/bash
set -e

: "${CTF_SECRET:?CTF_SECRET must be set}"
export CTF_SECRET

flag() { python3 /opt/generate_flags.py "$1"; }

DEPLOY_PASSWORD="Lockfile-Trust-99!"  # fixed/narrative -- discoverable only via the real RCE

echo "[*] Initializing Threadcount Software build installer..."

mkdir -p /opt/app
cp /opt/app_src/app.py /opt/app/app.py
sed -i "s/{flag1}/$(flag 1)/" /opt/app/app.py
sed -i "s/{flag2}/$(flag 2)/" /opt/app/app.py
sed -i "s/{flag3}/$(flag 3)/" /opt/app/app.py
sed -i "s/{flag4}/$(flag 4)/" /opt/app/app.py

if ! id build-runner &>/dev/null; then
    useradd -m -s /bin/bash build-runner
fi
echo "build-runner:${DEPLOY_PASSWORD}" | chpasswd
mkdir -p /run/sshd
ssh-keygen -A

HOME_DIR="/home/build-runner"
mkdir -p "$HOME_DIR/.build_secrets"
cat << EOF > "$HOME_DIR/.ci_deploy_password"
Artifact-store deploy credential (rotate every release, nobody has):
password: ${DEPLOY_PASSWORD}

flag5: $(flag 5)
EOF
chown -R build-runner:build-runner "$HOME_DIR"
chmod 700 "$HOME_DIR/.build_secrets"
chmod 600 "$HOME_DIR/.ci_deploy_password"

echo "$(flag 6)" > "$HOME_DIR/user.txt"
cat << EOF > "$HOME_DIR/notes.txt"
To-do:
- The installer parses the lockfile's sha256 field and then never
  compares it to anything. Nobody's fixed this since the ticket was
  filed.
- Ops gave me passwordless sudo on 'tar' for a one-off backup script,
  ages ago. Never got around to asking for anything narrower.

Flag 7: $(flag 7)
EOF
chown build-runner:build-runner "$HOME_DIR/user.txt" "$HOME_DIR/notes.txt"
chmod 600 "$HOME_DIR/user.txt"
chmod 644 "$HOME_DIR/notes.txt"

cat << EOF > /var/log/build-audit.log
[audit] threadcount.lock sha256 fields are parsed but never verified
[audit] build-runner has broad sudo on tar, flagged twice, never fixed

Flag 8: $(flag 8)
EOF
chown root:root /var/log/build-audit.log
chmod 600 /var/log/build-audit.log

cat << 'EOF' > /etc/sudoers.d/build-runner
build-runner ALL=(ALL) NOPASSWD: /usr/bin/tar
EOF
chmod 440 /etc/sudoers.d/build-runner

mkdir -p /root
cat << EOF > /root/decommission_notes.txt
This artifact store is getting replaced with a real content-addressed
store next quarter, where the fetch URL IS the hash. Until then, sudo
tar as root is apparently fine.

Flag 9: $(flag 9)
EOF
chmod 600 /root/decommission_notes.txt

echo "$(flag 10)" > /root/root.txt
chmod 600 /root/root.txt

cd /opt/app
python3 app.py &
exec /usr/sbin/sshd -D -e
