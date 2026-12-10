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
    openFirewall = true;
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
    openFirewall = true;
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
      ports = [
        "8080:8080"
        "6881:6881"
        "6881:6881/udp"
        "9191:9191"
        "8888:8888"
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
  # Firewall (explicitly open the *arr* ports)
  ########################################
  networking.firewall.allowedTCPPorts = [
    8096 # Jellyfin
    9696 # Prowlarr
    7878 # Radarr
    8989 # Sonarr
    6767 # Bazarr
    5055 # Seerr
    8080 # qBittorrent WebUI
    6881 # qBittorrent BitTorrent (TCP)
    9191 # Dispatcharr
  ];
  networking.firewall.allowedUDPPorts = [
    6881 # qBittorrent BitTorrent (DHT/uTP)
  ];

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
