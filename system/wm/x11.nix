{
  pkgs,
  lib,
  systemSettings,
  ...
}:
#xserver nix install xserver
{
  services.xserver = {
    enable = true;
    # "displaylink" also enables evdi + the dlm service, needed by the dock under Wayland too
    videoDrivers =
      lib.optionals systemSettings.displaylink ["displaylink"]
      ++ ["modesetting"];
    dpi = 96;
    xkb = {
      layout = "us";
      variant = "";
    };
    windowManager.qtile = {
      enable = true;
      extraPackages = python3Packages:
        with python3Packages; [
          # qtile-extras
        ];
    };
    #desktopManager.xfce.enable = true;
    # sessionCommands moved to system/hardware/autorandr.nix
    # This allows autorandr to handle display configuration across all WMs/DEs
  };

  services.desktopManager.plasma6.enable = true;

  services.displayManager = {
    defaultSession = lib.mkForce "niri";
    sddm = {
      # background = "/etc/nixos/background/default.jpg";
      enable = true;

      #Slick greeter configuration
      #  greeters.slick = {
      #   enable = true;
      #  theme.name = "Adwaita";

      # extraConfig = ''
      #    user-background = false
      #'';
      # };
    };
  };
}
