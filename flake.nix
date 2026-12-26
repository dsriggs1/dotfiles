{
  description = "NixOS configuration for my personal laptop";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/release-26.11";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    impermanence = {
      url = "github:nix-community/impermanence";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    # nur.url = "github:nix-community/NUR";
    stylix = {
      url = "github:danth/stylix/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixvim = {
      url = "github:nix-community/nixvim/nixos-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    firefox-addons = {
      url = "gitlab:rycee/nur-expressions?dir=pkgs/firefox-addons";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    #nixarr = {
    #url = "github:rasmus-kirk/nixarr";
    #inputs.nixpkgs.follows = "nixpkgs";
    #};
    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
    kwin-effects-better-blur-dx = {
      url = "github:xarblu/kwin-effects-better-blur-dx";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixgl = {
      url = "github:nix-community/nixGL";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
      inputs.home-manager.follows = "home-manager";
    };
    dms = {
      url = "github:AvengeMedia/DankMaterialShell/stable";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    niri = {
      url = "github:sodiboo/niri-flake";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
      inputs.nixpkgs-stable.follows = "nixpkgs";
    };
  };

  outputs = {
    self,
    nixpkgs,
    nixpkgs-unstable,
    #nur,
    home-manager,
    firefox-addons,
    #nixarr,
    stylix,
    nixvim,
    disko,
    impermanence,
    plasma-manager,
    ...
  } @ inputs: let
    systemSettings = {
      system = "x86_64-linux";
      timezone = "America/New_York";
      hostname = "nixos"; # hostname
      profile = "personal"; # select a profile defined from my profiles directory
      locale = "en_US.UTF-8"; # select locale
      device = "/dev/nvme0n1"; # disk device - install.sh auto-detects and patches this
      # DisplayLink (Dell dock): evdi, dlm service and udev rules. Its driver zip is
      # proprietary and must be added by hand: sudo nix-store --add-fixed sha256 <zip>
      # install.sh sets this to false (uncommitted) for the first install; restore after first boot.
      displaylink = true; # install.sh toggles this
    };

    userSettings = {
      username = "sean"; # username
      name = "Sean"; # name/identifier
      email = "dsriggs1@gmail.com"; # email (used for certain configurations)
      dotfilesDir = "~/Github/dotfiles"; # absolute path of the local repo
      #theme = "io"; # selcted theme from my themes directory (./themes/)
      #wm = "hyprland"; # Selected window manager or desktop environment; must select one in both ./user/wm/ and ./system/wm/
      # window manager type (hyprland or x11) translator
      #wmType =
      # if ((wm == "hyprland") || (wm == "plasma"))
      #then "wayland"
      #else "x11";
      # browser = "qutebrowser"; # Default browser; must select one from ./user/app/browser/
      term = "alacritty"; # Default terminal command;
      #font = "Intel One Mono"; # Selected font
      #fontPkg = pkgs.intel-one-mono; # Font package
      #editor = "neovide"; # Default editor;
      homeDir = "/home/sean";
    };

    keybindings = import ./settings/keybindings.nix;

    # Define pkgs-unstable for packages not available in stable
    pkgs-unstable = import nixpkgs-unstable {
      system = systemSettings.system;
      config.allowUnfree = true;
    };
  in {
    #apps.x86_64-linux = {
    # disko = disko.defaultApp.x86_64-linux;
    # };
    nixosConfigurations.${systemSettings.hostname} = nixpkgs.lib.nixosSystem {
      system = systemSettings.system;
      specialArgs = {
        inherit systemSettings userSettings keybindings pkgs-unstable inputs;
        #nur = import nur {
        #system = systemSettings.system;
        #config.allowUnfree = true;
        #};
        #nixarr = import nixarr {
        #system = systemSettings.system;
        #config.allowUnfree = true;
        #};
      };
      modules = [
        #    ./disko-config.nix
        # Import the previous configuration.nix we used,
        # so the old configuration file still takes effect
        ./configuration.nix
        #./nixos/servarr/configuration.nix
        inputs.disko.nixosModules.disko
        #nixarr.nixosModules.default
        stylix.nixosModules.stylix
        inputs.impermanence.nixosModules.impermanence
        home-manager.nixosModules.home-manager
        #   (import ./disko-config.nix {device = "/dev/vda";})
        {
          #   home-manager.extraSpecialArgs = specialArgs;

          home-manager.extraSpecialArgs = {
            inherit inputs userSettings keybindings pkgs-unstable;
            isNixOS = true;
          };

          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.backupFileExtension = "backup";
          # Replace an old .backup instead of failing activation (e.g. files KDE
          # created on first login before home-manager had run)
          home-manager.overwriteBackup = true;
          home-manager.sharedModules = [
            nixvim.homeModules.nixvim
            inputs.plasma-manager.homeModules.plasma-manager
            inputs.zen-browser.homeModules.beta
            inputs.dms.homeModules.dank-material-shell
            inputs.niri.homeModules.niri
          ];
          home-manager.users.${userSettings.username} = import ./home.nix;
        }
      ];
    };

    # Standalone home-manager configuration (for non-NixOS systems)
    homeConfigurations.${userSettings.username} = home-manager.lib.homeManagerConfiguration {
      pkgs = nixpkgs.legacyPackages.${systemSettings.system};
      extraSpecialArgs = {
        inherit inputs userSettings keybindings pkgs-unstable;
        isNixOS = false;
      };
      modules = [
        stylix.homeModules.stylix
        nixvim.homeModules.nixvim
        inputs.plasma-manager.homeModules.plasma-manager
        inputs.dms.homeModules.dank-material-shell
        inputs.zen-browser.homeModules.beta
        inputs.niri.homeModules.niri
        ./home.nix
      ];
    };
  };
}
