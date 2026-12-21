#!/usr/bin/env nix-shell
#!nix-shell -i bash -p git mkpasswd
# shellcheck shell=bash
#
# Install this NixOS configuration onto a blank disk from the NixOS installer ISO.
#
# Usage:
#   ./install.sh [DEVICE]          # e.g. ./install.sh /dev/nvme0n1
#   BRANCH=my-branch ./install.sh  # install from a branch other than main
#
# What it does:
#   1. Clones the repo (BRANCH, default main) so disko and the system config come from one commit
#   2. Picks the target disk (argument, or first non-removable non-USB disk) and asks for confirmation
#   3. Partitions it with disko/btrfs-subvolumes.nix
#   4. Writes the user's hashed password to /persist/passwords/<user> (read by system/users.nix)
#   5. Places the repo at ~/Github/dotfiles on the /home subvolume (survives the root rollback)
#   6. Generates hardware-configuration.nix, patches the disk device in flake.nix, commits both locally
#   7. Runs nixos-install from that repo

set -euo pipefail
trap 'echo "ERROR: install.sh failed at line $LINENO: $BASH_COMMAND" >&2' ERR

if [[ $EUID -ne 0 ]]; then
  exec sudo BRANCH="${BRANCH:-main}" "$0" "$@"
fi

BRANCH="${BRANCH:-main}"
REPO_URL="https://github.com/dsriggs1/dotfiles"
REPO_SSH_URL="git@github.com:dsriggs1/dotfiles.git"
TARGET_USER="sean"
TARGET_UID=1000
TARGET_GID=100 # users
HOSTNAME_ATTR="nixos"
REPO_DEST="/mnt/home/$TARGET_USER/Github/dotfiles"
NIX=(nix --experimental-features "nix-command flakes")

# --- 1. Clone ----------------------------------------------------------------
WORK=$(mktemp -d)
echo "Cloning $REPO_URL (branch: $BRANCH)..."
git clone --branch "$BRANCH" "$REPO_URL" "$WORK/dotfiles"
SRC="$WORK/dotfiles"

# --- 2. Pick and confirm the target disk ------------------------------------
if [[ $# -ge 1 ]]; then
  DEVICE="$1"
else
  # First whole disk that is not removable and not attached over USB
  DEVICE=$(lsblk -dpn -o NAME,TYPE,RM,TRAN | awk '$2 == "disk" && $3 == "0" && $4 != "usb" {print $1; exit}')
fi

echo
lsblk -dp -o NAME,SIZE,MODEL,TRAN,RM,TYPE
echo

if [[ -z "${DEVICE:-}" || ! -b "$DEVICE" ]]; then
  echo "Error: no usable disk found (got '${DEVICE:-}'). Pass one explicitly: ./install.sh /dev/XXX" >&2
  exit 1
fi

echo "Target disk: $DEVICE"
echo "ALL DATA ON $DEVICE WILL BE DESTROYED."
read -r -p "Type the device path again to confirm: " CONFIRM
if [[ "$CONFIRM" != "$DEVICE" ]]; then
  echo "Confirmation did not match. Aborting." >&2
  exit 1
fi

# --- 3. Partition ------------------------------------------------------------
"${NIX[@]}" run github:nix-community/disko -- \
  --mode disko "$SRC/disko/btrfs-subvolumes.nix" --arg device "\"$DEVICE\""

# --- 4. User password (users.mutableUsers = false reads this file) ----------
while true; do
  read -r -s -p "Password for $TARGET_USER: " P1
  echo
  read -r -s -p "Password (again): " P2
  echo
  if [[ -z "$P1" ]]; then
    echo "Empty password, try again."
  elif [[ "$P1" != "$P2" ]]; then
    echo "Passwords do not match, try again."
  else
    break
  fi
done
install -d -m 700 /mnt/persist/passwords
(
  umask 077
  printf '%s' "$P1" | mkpasswd -m yescrypt --stdin >"/mnt/persist/passwords/$TARGET_USER"
)
unset P1 P2

# Root of the impermanence store (impermanence.nix: /persist/system)
mkdir -p /mnt/persist/system

# --- 5. Place the repo on the persistent /home subvolume --------------------
mkdir -p "$(dirname "$REPO_DEST")"
cp -a "$SRC" "$REPO_DEST"
cd "$REPO_DEST"

# --- 6. Hardware config + disk device ---------------------------------------
nixos-generate-config --no-filesystems --root /mnt --show-hardware-config >hardware-configuration.nix

MARKER="install.sh auto-detects"
if [[ $(grep -c "$MARKER" flake.nix) -ne 1 ]]; then
  echo "Error: expected exactly one line in flake.nix containing '$MARKER'" >&2
  exit 1
fi
sed -i "/$MARKER/ s|device = \"[^\"]*\"|device = \"$DEVICE\"|" flake.nix
grep -n "$MARKER" flake.nix

git add hardware-configuration.nix flake.nix
if ! git diff --cached --quiet; then
  git -c user.name="$(git log -1 --format=%an)" -c user.email="$(git log -1 --format=%ae)" \
    commit -q -m "chore(hardware): generated config for $HOSTNAME_ATTR on $DEVICE"
fi
git remote set-url origin "$REPO_SSH_URL"

# --- 7. Install --------------------------------------------------------------
nixos-install --root /mnt --flake "$REPO_DEST#$HOSTNAME_ATTR" --no-root-passwd

chown -R "$TARGET_UID:$TARGET_GID" "/mnt/home/$TARGET_USER"
rm -rf "$WORK"

cat <<EOF

Installation complete.
  - Config repo: ~/Github/dotfiles (branch $BRANCH)
  - A local commit holds the generated hardware-configuration.nix and disk device.
    Push it after first login:  cd ~/Github/dotfiles && git push
  - Root login is disabled; use sudo as $TARGET_USER.

Remove the installer media and reboot.
EOF
