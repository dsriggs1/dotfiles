{
  config,
  lib,
  ...
}: {
  fileSystems."/persist".neededForBoot = true;

  # Rotate btrfs root subvolume on each boot; old roots are kept for 30 days
  boot.initrd.systemd.services.rollback = {
    description = "Rollback BTRFS root subvolume to a blank snapshot";
    wantedBy = ["initrd.target"];
    after = ["dev-mapper-root_vg\\x2droot.device"];
    before = ["sysroot.mount"];
    unitConfig.DefaultDependencies = "no";
    serviceConfig.Type = "oneshot";
    script = ''
      mkdir /btrfs_tmp
      mount -o subvol=/ /dev/mapper/root_vg-root /btrfs_tmp
      if [[ -e /btrfs_tmp/root ]]; then
        mkdir -p /btrfs_tmp/old_roots
        timestamp=$(date --date="@$(stat -c %Y /btrfs_tmp/root)" "+%Y-%m-%-d_%H:%M:%S")
        mv /btrfs_tmp/root "/btrfs_tmp/old_roots/$timestamp"
      fi

      delete_subvolume_recursively() {
        IFS=$'\n'
        for i in $(btrfs subvolume list -o "$1" | cut -f 9- -d ' '); do
          delete_subvolume_recursively "/btrfs_tmp/$i"
        done
        btrfs subvolume delete "$1"
      }

      for i in $(find /btrfs_tmp/old_roots/ -maxdepth 1 -mtime +30); do
        delete_subvolume_recursively "$i"
      done

      btrfs subvolume create /btrfs_tmp/root
      umount /btrfs_tmp
    '';
  };
  # impermanence copies each persisted parent's mode onto the live path at every
  # activation. /persist/.../var/lib/private is created 0755, which would reset
  # /var/lib/private to 0755, and systemd then refuses to start DynamicUser
  # services (ollama) on `switch`. Keep the persistent copy at the 0700 systemd needs.
  systemd.tmpfiles.rules = ["z /persist/system/var/lib/private 0700 root root -"];

  environment.persistence."/persist/system" = {
    hideMounts = true;
    directories =
      [
        "/etc/nixos"
        "/var/log"
        "/var/lib/bluetooth"
        "/var/lib/nixos"
        "/var/lib/systemd/coredump"
        # "/var/lib/expressvpn"
        "/var/lib/gluetun"
        "/var/lib/tailscale" # Tailscale login; without this every reboot logs it out
        "/var/lib/jellyfin"
        "/var/lib/sonarr"
        "/var/lib/radarr"
        "/var/lib/bazarr"
        "/var/lib/qBittorrent"
        "/var/lib/private/prowlarr"
        "/var/lib/private/jellyseerr"
        "/var/lib/private/ollama" # Pulled models (several GB); re-downloading every boot is wasteful
        "/var/lib/dispatcharr"
        "/var/lib/libvirt"
        "/var/lib/mysql"
        {
          directory = "/srv/media";
          user = "sean";
          group = "media";
          mode = "0775";
        }
        "/etc/NetworkManager/system-connections"
        "/data/media/.state"
        "/data/media/library"
        # "/home/sean/Downloads"
        # "/home/sean/Downloads/dotfiles"
      ]
      # The colord user only exists when colord is enabled; persisting it otherwise
      # fails the activation on fresh installs (chown: invalid user)
      ++ lib.optional config.services.colord.enable {
        directory = "/var/lib/colord";
        user = "colord";
        group = "colord";
        mode = "u=rwX,g=rX,o=";
      };
    files = [
      "/etc/machine-id"
      #      "/etc/systemd/system/expressvpn.service"
      #{
      # file="/var/keys/secret_file";
      # parentDirectory = {mode="u=rwX,g=rX,o=";};
      #}
    ];
  };
}
