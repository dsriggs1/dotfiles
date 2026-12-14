{pkgs, ...}: {
  ########################################
  # Shared folders & permissions
  ########################################
  # A shared "media" group so all services can read/write the same folders.
  users.groups.media = {};

  # Add your user so you can manage files too.
  users.users.sean.extraGroups = ["media"];

  # Add the service users to the media group (these users are created by the modules).
  users.groups.media.members = [
    "jellyfin"
    "prowlarr"
    "radarr"
    "sonarr"
    # "qbittorrent" # replaced by linuxserver container running as PUID=1000/PGID=997
    "bazarr"
  ];

  # Create the directory structure at boot with sane perms.
  # Owner: sean, Group: media, Mode: 0775 (group-writable)
  systemd.tmpfiles.rules = [
    "d /srv 0755 root root - -"
    "d /srv/media 0775 sean media - -"
    "d /srv/media/movies 0775 sean media - -"
    "d /srv/media/shows 0775 sean media - -"
    "d /srv/media/fights 0775 sean media - -"
    "d /srv/downloads 0775 sean media - -"
    "d /srv/downloads/incomplete 0775 sean media - -"
    "d /srv/downloads/completed 0775 sean media - -"
    "d /srv/backups 0775 sean media - -"
    "d /srv/backups/configs 0775 sean media - -"
    "d /var/lib/dispatcharr 0775 root root - -"
  ];

  ########################################
  # Services
  ########################################
  services.jellyfin = {
    enable = true;
    openFirewall = false; # home network only — see firewall section below
    user = "jellyfin";
    group = "media";
    dataDir = "/var/lib/jellyfin";
    # You'll point Jellyfin libraries to:
    #  - /srv/media/movies
    #  - /srv/media/shows
    #  - /srv/media/fights
  };

  services.sonarr = {
    enable = true; # Web UI on 8989 by default
    dataDir = "/var/lib/sonarr";
    user = "sonarr";
    group = "media";
  };

  services.radarr = {
    enable = true; # Web UI on 7878 by default
    dataDir = "/var/lib/radarr";
    user = "radarr";
    group = "media";
  };

  services.prowlarr = {
    enable = true; # Web UI on 9696 by default
  };

  services.bazarr = {
    enable = true; # Web UI on 6767 by default
    user = "bazarr";
    group = "media";
  };

  # services.qbittorrent = {
  #   enable = true; # Web UI on 8080 by default
  #   openFirewall = true;
  #   user = "qbittorrent";
  #   group = "media";
  # };
  # Replaced by gluetun + qbittorrent OCI containers below

  services.seerr = {
    enable = true;
    openFirewall = false; # home network only — see firewall section below
    # Port 5055 by default
  };

  ########################################
  # OCI Containers
  ########################################
  virtualisation.oci-containers.containers = {
    dispatcharr = {
      image = "ghcr.io/dispatcharr/dispatcharr:latest";
      dependsOn = ["gluetun"];
      extraOptions = ["--network=container:gluetun"];
      volumes = ["/var/lib/dispatcharr:/data"];
      environment = {
        DISPATCHARR_ENV = "aio";
      };
      autoStart = true;
    };

    gluetun = {
      image = "qmcgaw/gluetun:latest";
      extraOptions = [
        "--cap-add=NET_ADMIN"
        "--device=/dev/net/tun:/dev/net/tun"
      ];
      # Published on localhost only. Podman port mappings bypass the NixOS
      # firewall, so binding to 127.0.0.1 is what keeps these off the network.
      # Sonarr/Radarr reach qBittorrent via localhost:8080.
      ports = [
        "127.0.0.1:8080:8080" # qBittorrent WebUI
        "127.0.0.1:9191:9191" # Dispatcharr
        "127.0.0.1:8888:8888" # HTTP proxy: Firefox browses through the VPN (see firefox.nix)
      ];
      environment = {
        VPN_SERVICE_PROVIDER = "protonvpn";
        HTTPPROXY = "on";
        VPN_TYPE = "wireguard";
        SERVER_COUNTRIES = "United States";
        FIREWALL_OUTBOUND_SUBNETS = "192.168.0.0/16";
      };
      environmentFiles = ["/var/lib/gluetun/credentials.env"];
      volumes = ["/var/lib/gluetun:/gluetun"];
      autoStart = true;
    };

    qbittorrent = {
      image = "lscr.io/linuxserver/qbittorrent:latest";
      dependsOn = ["gluetun"];
      extraOptions = ["--network=container:gluetun"];
      volumes = [
        "/var/lib/qBittorrent:/config"
        "/srv/downloads:/downloads"
        "/srv/media:/media"
      ];
      environment = {
        PUID = "1000";
        PGID = "997";
        TZ = "America/New_York";
        WEBUI_PORT = "8080";
      };
      autoStart = true;
    };
  };

  ########################################
  # mDNS — advertise nixos.local on all active interfaces
  ########################################
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
    settings.publish = {
      disable-publishing = false;
      publish-addresses = true;
      publish-domain = true;
    };
  };

  ########################################
  # Firewall
  ########################################
  # Jellyfin and Seerr: reachable from the home network only (plus Tailscale,
  # see system/security/tailscale.nix). The *arr admin UIs, qBittorrent and
  # Dispatcharr are not opened at all — use them via localhost on this machine.
  # These rules are inserted before the firewall's final reject rule.
  networking.firewall.extraCommands = ''
    iptables -A nixos-fw -p tcp --dport 8096 -s 192.168.1.0/24 -j nixos-fw-accept # Jellyfin
    iptables -A nixos-fw -p udp --dport 7359 -s 192.168.1.0/24 -j nixos-fw-accept # Jellyfin discovery (Roku)
    iptables -A nixos-fw -p tcp --dport 5055 -s 192.168.1.0/24 -j nixos-fw-accept # Seerr
  '';

  ########################################
  # Systemd Service Dependencies
  ########################################
  # Ensure Jellyfin starts after the *arr services for proper integration
  systemd.services.jellyfin = {
    after = ["sonarr.service" "radarr.service"];
    wants = ["sonarr.service" "radarr.service"];
  };

  # Block suspend while Jellyfin is running so the server stays reachable
  # regardless of idle timers, lid close, or DE power management.
  # Releasing happens automatically when jellyfin.service stops.
  systemd.services.jellyfin-sleep-inhibit = {
    description = "Prevent sleep while Jellyfin is running";
    bindsTo = ["jellyfin.service"];
    after = ["jellyfin.service"];
    wantedBy = ["multi-user.target"];
    serviceConfig = {
      Type = "simple";
      ExecStart = "${pkgs.systemd}/bin/systemd-inhibit --what=sleep --who=Jellyfin --why='Jellyfin media server is running' --mode=block ${pkgs.coreutils}/bin/sleep infinity";
      Restart = "on-failure";
    };
  };
}
