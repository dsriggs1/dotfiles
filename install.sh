#!/usr/bin/env nix-shell
#!nix-shell -i bash -p git mkpasswd btrfs-progs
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
#   7. Turns DisplayLink off for this build (driver zip is proprietary; re-enable after first boot)
#   8. Adds temporary swap if RAM is low, then runs nixos-install from that repo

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

# DisplayLink's driver zip is proprietary and can't be fetched by Nix, so build the
# first install without it. Left as an uncommitted change (flakes read the working
# tree), so `git restore flake.nix` turns it back on after first boot.
DL_MARKER="install.sh toggles this"
if [[ $(grep -c "$DL_MARKER" flake.nix) -ne 1 ]]; then
  echo "Error: expected exactly one line in flake.nix containing '$DL_MARKER'" >&2
  exit 1
fi
sed -i "/$DL_MARKER/ s|displaylink = true|displaylink = false|" flake.nix
grep -n "$DL_MARKER" flake.nix

# --- 7. Install --------------------------------------------------------------
# Evaluating this config needs roughly 8 GiB of RAM + swap; the installer has no swap.
MIN_KB=$((8 * 1024 * 1024))
mem_plus_swap() { awk '/^(MemTotal|SwapTotal):/ {s += $2} END {print s}' /proc/meminfo; }
SWAP_PART=/dev/disk/by-partlabel/disk-main-swap
SWAPFILE=""
if [[ $(mem_plus_swap) -lt $MIN_KB && -e $SWAP_PART ]] && ! swapon --show=NAME --noheadings | grep -q .; then
  swapon "$SWAP_PART" || true
fi
if [[ $(mem_plus_swap) -lt $MIN_KB ]]; then
  SWAPFILE=/mnt/swapfile
  echo "Low memory: adding temporary 8 GiB swap file at $SWAPFILE"
  btrfs filesystem mkswapfile --size 8g "$SWAPFILE"
  swapon "$SWAPFILE"
fi

# Keep build temp files on the target disk, not the installer's RAM-backed /tmp
mkdir -p /mnt/tmp
TMPDIR=/mnt/tmp nixos-install --root /mnt --flake "$REPO_DEST#$HOSTNAME_ATTR" --no-root-passwd

# The swap file sits on the root subvolume; the rollback would keep it for 30 days
if [[ -n $SWAPFILE ]]; then
  swapoff "$SWAPFILE"
  rm -f "$SWAPFILE"
fi
rm -rf /mnt/tmp

chown -R "$TARGET_UID:$TARGET_GID" "/mnt/home/$TARGET_USER"
rm -rf "$WORK"

cat <<EOF

Installation complete.
  - Config repo: ~/Github/dotfiles (branch $BRANCH)
  - A local commit holds the generated hardware-configuration.nix and disk device.
    Push it after first login:  cd ~/Github/dotfiles && git push
  - Root login is disabled; use sudo as $TARGET_USER.

DisplayLink (Dell dock) is OFF for this first install. After first login:
    sudo nix-store --add-fixed sha256 /path/to/displaylink-<version>.zip
    cd ~/Github/dotfiles && git restore flake.nix
    sudo nixos-rebuild switch --flake .#$HOSTNAME_ATTR

Remove the installer media and reboot.
EOF
