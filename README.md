# dotfiles

NixOS configuration for a personal laptop, built with flakes, home-manager, nixvim,
stylix, plasma-manager, disko and impermanence (root is rolled back on every boot;
state lives in `/persist` and `/home`).

## Installing on a new system

The installer wipes the target disk and installs this config straight from `main`.

### 1. Boot the installer

1. Download the NixOS **minimal** ISO from <https://nixos.org/download> and write it to
   a USB stick (`dd`, Ventoy, etc.).
2. Boot it in **UEFI mode** (the config uses GRUB with EFI; legacy BIOS won't work).
3. Get online. Ethernet works out of the box. For Wi-Fi the minimal ISO uses wpa_supplicant:
   ```bash
   sudo systemctl start wpa_supplicant
   wpa_cli
   > add_network
   > set_network 0 ssid "MySSID"
   > set_network 0 psk "password"
   > enable_network 0
   > quit
   ```
4. Check that you have a connection: `ping -c 3 github.com`.

### 2. Run the install script

Copy and paste this block into the installer shell:

```bash
curl -fsSL -o /tmp/install.sh https://raw.githubusercontent.com/dsriggs1/dotfiles/main/install.sh && chmod +x /tmp/install.sh && /tmp/install.sh
```

It auto-detects the first internal disk. Other options:

```bash
/tmp/install.sh /dev/nvme0n1           # pick the disk explicitly
BRANCH=my-branch /tmp/install.sh       # install from another branch
```

The script will:

- list the disks, then ask you to **type the device path again** to confirm the wipe
- partition the disk with `disko/btrfs-subvolumes.nix` (LVM + btrfs subvolumes)
- prompt for the user password, stored hashed in `/persist/passwords/sean`
  (`users.mutableUsers = false`, so this is the only way to set it)
- place the repo at `~/Github/dotfiles`
- generate `hardware-configuration.nix`, write the disk device into `flake.nix`, and
  commit both **locally**
- build without DisplayLink (see step 4)
- add temporary swap if RAM + swap is under 8 GiB, then run `nixos-install`

The first install downloads and builds the full system (~43 GB), so expect it to take a while.

### 3. Reboot and first login

Remove the USB stick, reboot, and log in as `sean`. Root login is disabled, so use `sudo`.

Home-manager is applied on first boot. A user service clones the extra repos in the
background once the network is up, so they may take a minute to appear.

### 4. After first login

**Push the generated hardware config.** The installer left a local commit on `main` with
this machine's `hardware-configuration.nix` and disk device. Pushing needs an SSH key
registered on GitHub:

```bash
./generate_ssh.sh <email> ~/Github/dotfiles   # creates a key and prints it; add it at github.com/settings/keys
cd ~/Github/dotfiles
git push
```

> Pushing replaces the hardware config of any other machine that uses `main`.
> If this is a second machine, push to a separate branch instead.

**Re-enable DisplayLink** (Dell dock). Its driver zip is proprietary and can't be
fetched by Nix, so the installer turned it off with an uncommitted change to `flake.nix`.
Download the DisplayLink zip, then:

```bash
sudo nix-store --add-fixed sha256 /path/to/displaylink-<version>.zip
cd ~/Github/dotfiles
git restore flake.nix
sudo nixos-rebuild switch --flake .#nixos
```

If you don't use the dock, set `displaylink = false;` in `flake.nix` and commit it instead.

## Testing an install in a VM

`create-vm.sh` creates a libvirt VM (`qemu:///session`, UEFI, 8 GB RAM, 120 GB disk),
boots the minimal ISO, and runs `install.sh` over the serial console in your terminal.
You can paste into that terminal like any other. Edit `ISO_PATH` and `INSTALL_BRANCH`
at the top of the script, then:

```bash
# remove an existing test VM first
virsh --connect qemu:///session destroy nixos-vm
virsh --connect qemu:///session undefine nixos-vm --nvram --remove-all-storage

./create-vm.sh
```

Detach from the console with `Ctrl+]`. Reattach with
`virsh --connect qemu:///session console nixos-vm --force`. To get a serial shell on the
installed system, run `sudo systemctl start serial-getty@ttyS0.service` inside the VM first.

## Day-to-day

```bash
sudo nixos-rebuild switch --flake .#nixos   # apply changes
nixos-rebuild build --flake .#nixos         # build only, no activation
nix flake update                            # update inputs
alejandra .                                 # format
```

See `CLAUDE.md` for the module layout and repo conventions.
