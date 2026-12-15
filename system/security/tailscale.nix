{...}: {
  services.tailscale = {
    enable = true;
    openFirewall = true; # UDP 41641: lets devices connect directly instead of via Tailscale's relays
  };

  # Opened on the Tailscale interface only; nothing new opens on Wi-Fi or Ethernet
  networking.firewall.interfaces.tailscale0 = {
    allowedTCPPorts = [
      22 # SSH from Termux
      8096 # Jellyfin away from home
      5055 # Seerr away from home
    ];
    allowedUDPPortRanges = [
      {
        from = 60000;
        to = 61000;
      } # mosh
    ];
  };

  # mosh: like SSH but survives cellular dropouts and network switches
  programs.mosh = {
    enable = true;
    openFirewall = false; # the default would open these ports on every interface
  };
}
