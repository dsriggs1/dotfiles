{pkgs, ...}: {
  # ExpressVPN deprecated — replaced by gluetun container in system/app/jellyfin.nix
  # services.expressvpn = {
  #   enable = true;
  # };

  # environment.systemPackages = [pkgs.expressvpn];

  # systemd.services.expressvpn = {
  #   requires = ["var-lib-expressvpn.mount"];
  #   after = ["var-lib-expressvpn.mount" "network-online.target"];
  #   before = ["umount.target"];
  #   serviceConfig = {
  #     TimeoutStopSec = 10;
  #   };
  # };
}
