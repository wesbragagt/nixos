#!/usr/bin/env bash
# Store the Bitwarden master password for this host and user, so
# bitwarden-ssh-agent unlocks itself after a reboot.
set -euo pipefail
umask 077

bw="$HOME/.local/bin/bw"
dir="$HOME/.config/credstore.encrypted"
export SSH_AUTH_SOCK="$HOME/.bitwarden-ssh-agent.sock"

unit=$(systemctl --user cat bitwarden-ssh-agent)
if [[ "$unit" != *bw_master_password* ]]; then
  echo "bitwarden-ssh-agent does not load a stored password on this host." >&2
  exit 1
fi

# Hosts that pass the API key to the service sign in on their own.
if [[ "$unit" != *bw_api_key* ]] &&
  "$bw" status | grep -q '"status":"unauthenticated"'; then
  echo "Sign in with your personal API key (web vault: Settings > Security > Keys)."
  "$bw" login --apikey
fi

install -d -m 700 "$dir"
tmp=$(mktemp "$dir/.bw_master_password.XXXXXXXX")
trap 'rm -f "$tmp"' EXIT
systemd-ask-password -n "Bitwarden master password:" |
  systemd-creds encrypt --user --with-key=host --name=bw_master_password - - > "$tmp"
test -s "$tmp"
mv "$tmp" "$dir/bw_master_password"
systemctl --user reset-failed bitwarden-ssh-agent
systemctl --user restart bitwarden-ssh-agent || true

echo "Waiting for the agent to unlock..."
for _ in {1..30}; do
  if timeout 2 ssh-add -l 2>/dev/null; then
    echo "Unlocked. This host will unlock itself after a reboot."
    exit 0
  fi
  sleep 2
done
# The agent exits when a stored password fails, which would also block manual unlock.
rm -f "$dir/bw_master_password"
systemctl --user reset-failed bitwarden-ssh-agent
systemctl --user restart bitwarden-ssh-agent || true
echo "The agent did not unlock, so the stored password was removed. Check the password and run this script again." >&2
exit 1
