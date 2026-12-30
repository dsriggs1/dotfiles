{
  config,
  pkgs,
  lib,
  userSettings,
  keybindings,
  pkgs-unstable,
  inputs,
  isNixOS,
  ...
}: {
  imports = [
    ./user/app/terminal/sh.nix
    # ./firefox.nix
    ./user/app/git/git.nix
    ./user/app/ssh/ssh.nix
    ./user/app/vscode/vscode.nix
    ./user/app/browser/firefox.nix
    ./user/app/browser/zen-browser.nix
    ./neovim/nixvim.nix
    ./user/app/tmux/tmux.nix
    ./user/app/tmux/tmuxinator.nix
    ./user/app/terminal/starship.nix
    ./user/app/terminal/zoxide.nix
    ./user/app/plasma-manager/plasma.nix
    ./user/app/hyprland/hyprland.nix
    ./user/app/niri/niri.nix
    ./user/app/autorandr/autorandr.nix
    ./user/app/kanshi/kanshi.nix
    ./user/app/backup/rsync.nix
    ./user/app/dms/dms.nix
    ./user/app/opencode/opencode.nix
  ];

  home.username = userSettings.username;
  home.homeDirectory = userSettings.homeDir;

  # Example themes: https://github.com/tinted-theming/schemes/tree/spec-0.11/base16
  # Some example color schemes that can be turned on/off
  stylix.image = ./wallpapers/Fantasy-Autumn.png;
  stylix.targets.gnome.enable = false;
  programs.alacritty = {
    enable = true;
    package =
      if isNixOS
      then pkgs.alacritty
      else
        pkgs.writeShellScriptBin "alacritty" ''
          exec ${inputs.nixgl.packages.${pkgs.stdenv.hostPlatform.system}.nixGLIntel}/bin/nixGLIntel \
            ${pkgs.alacritty}/bin/alacritty "$@"
        '';
  };
  #stylix.base16Scheme = "${pkgs.base16-schemes}/share/themes/dracula.yaml";
  #  stylix.base16Scheme = "${pkgs.base16-schemes}/share/themes/oxocarbon-dark.yaml";
  #stylix.base16Scheme = "/home/sean/Downloads/dotfiles/themes/cyborg_girl";
  home.packages =
    (with pkgs; [
      # Browsers & communication
      # firefox - installed via programs.firefox in ./user/app/browser/firefox.nix
      element-desktop

      # Editors & IDEs
      # vscode - installed via programs.vscode in ./user/app/vscode/vscode.nix
      # neovim - installed via nixvim module in ./neovim/nixvim.nix
      pycharm

      # Terminals
      # alacritty - installed via programs.alacritty.enable in home.nix
      kitty

      # Shell & CLI tools
      # nushell - installed via programs.nushell in ./user/app/terminal/sh.nix
      # starship - installed via programs.starship in ./user/app/terminal/starship.nix
      zoxide # Config only in ./user/app/terminal/zoxide.nix
      eza
      fzf
      btop
      fastfetch
      pfetch
      figlet
      gum
      xclip
      wl-clipboard # Wayland clipboard tool

      # File managers & utilities
      thunar
      mousepad
      yazi

      # Media players
      mpv
      vlc
      kodi

      # Document viewers
      kdePackages.okular
      texworks

      # Note-taking & knowledge management
      obsidian

      # Development tools
      # git - installed via programs.git in ./user/app/git/git.nix
      alejandra # Nix formatter
      nil # Nix LSP
      # opencode - installed via programs.opencode in ./user/app/opencode/opencode.nix
      R
      rstudio
      tmuxinator # Config only in ./user/app/tmux/tmuxinator.nix

      # Formatters
      black # Python
      google-java-format # Java
      prettierd # JavaScript/JSON/etc
      rustfmt # Rust
      stylua # Lua

      # Rofi & plugins
      rofi
      rofi-bluetooth
      rofi-power-menu
      rofi-screenshot

      # Desktop utilities
      dunst # Notifications
      pywal # Theming
      inotify-tools
      xautolock
      xfce4-power-manager
      tumbler
      pavucontrol # Audio control
      qalculate-gtk # Calculator

      # KDE/compositor effects
      kdePackages.krohnkite
      kde-rounded-corners
      kara

      # Cloud sync
      nextcloud-client
      pcloud

      # Networking & remote
      proton-vpn
      freerdp # Remote desktop
      deskflow # Input sharing

      # Containers & dev tools
      distrobox
      dnsmasq

      # Torrents
      qbittorrent

      # AI/productivity
      claude-code
      mcp-nixos

      # Qtile
      python3Packages.qtile-extras

      # Neovim plugins
      vimPlugins.plenary-nvim

      # GitHub SSH setup script
      (writeShellScriptBin "setup-github-ssh" (builtins.readFile ./scripts/setup-github-ssh.sh))
    ])
    ++ [
      inputs.kwin-effects-better-blur-dx.packages.${pkgs.stdenv.hostPlatform.system}.default # Wayland
    ];

  home.file.".claude/settings.json".text = builtins.toJSON {
    # Keep session transcripts for a year (default 30 days) so usage history survives.
    cleanupPeriodDays = 365;
    mcpServers = {
      nixos = {
        command = "mcp-nixos";
        args = [];
      };
    };
  };

  home.file.".config/stylix/wallpaper".source = config.stylix.image;

  home.file.".config/stylix/fonts.json" = {
    text = builtins.toJSON {
      desktop = config.stylix.fonts.sizes.desktop;
      applications = config.stylix.fonts.sizes.applications;
      terminal = config.stylix.fonts.sizes.terminal;
    };
  };

  home.file.".config/qtile/keybindings.json" = {
    text = builtins.toJSON keybindings;
  };

  home.file.".config/qtile/config.py" = {
    source = ./qtile/config.py;
  };

  xdg.userDirs.enable = true;
  # Pin legacy default (changed in home-manager 26.05)
  xdg.userDirs.setSessionVariables = true;

  xdg.userDirs.createDirectories = true;

  xdg.userDirs = {
    music = "$HOME/Music";
    #  downloads = "$HOME/Downloads";
    documents = "$HOME/Documents";
    pictures = "$HOME/Pictures";
    videos = "$HOME/Videos";
    #  books = "$HOME/Books";

    extraConfig = {
      BOOKS = "$HOME/Books";
      GITHUB = "$HOME/Github";
      OBSIDIAN = "$HOME/Documents/Obsidian-Vaults";
    };
  };

  # Obsidian vault structure for NixOS notes
  home.file."Documents/Obsidian-Vaults/NixOS-Notes/README.md".text = ''
    # NixOS Configuration Notes

    This vault contains notes, session logs, and documentation from Claude Code sessions and NixOS configuration work.

    ## Vault Structure

    - **ClaudeCode-Sessions/**: Logs and notes from Claude Code work sessions
    - **Configurations/**: Documentation of specific configuration changes
    - **Troubleshooting/**: Solutions to problems encountered
    - **Packages/**: Notes on installed packages and their configurations
    - **Modules/**: Documentation of custom modules and their options

    ## Quick Links

    - [Dotfiles Repository](file:///${userSettings.homeDir}/Github/dotfiles)
    - [CLAUDE.md](file:///${userSettings.homeDir}/Github/dotfiles/CLAUDE.md)
    - [Module Options Documentation](file:///${userSettings.homeDir}/Github/dotfiles/docs/MODULE-OPTIONS.md)
  '';

  home.file."Documents/Obsidian-Vaults/NixOS-Notes/ClaudeCode-Sessions/.gitkeep".text = "";
  home.file."Documents/Obsidian-Vaults/NixOS-Notes/Configurations/.gitkeep".text = "";
  home.file."Documents/Obsidian-Vaults/NixOS-Notes/Troubleshooting/.gitkeep".text = "";
  home.file."Documents/Obsidian-Vaults/NixOS-Notes/Packages/.gitkeep".text = "";
  home.file."Documents/Obsidian-Vaults/NixOS-Notes/Modules/.gitkeep".text = "";

  home.file."Documents/Obsidian-Vaults/NixOS-Notes/ClaudeCode-Sessions/Session-Template.md".text = ''
    # Session - YYYY-MM-DD

    ## Goal
    [What you wanted to accomplish in this session]

    ## Changes Made
    -
    -
    -

    ## Files Modified
    - `path/to/file.nix` - [brief description]

    ## Commands Run
    ```bash
    # Commands used during this session
    ```

    ## Learnings
    -
    -

    ## Follow-up Tasks
    - [ ]
    - [ ]

    ## References
    - [[Related Note]]
    - [External Link]()
  '';

  home.file."Documents/Obsidian-Vaults/NixOS-Notes/Configurations/Configuration-Template.md".text = ''
    # [Configuration Name]

    ## Overview
    [Brief description of what this configuration does]

    ## Location
    `path/to/config.nix`

    ## Key Options
    ```nix
    # Important configuration options
    ```

    ## Related Modules
    - [[Module Name]]

    ## Documentation
    - [Official Docs]()
    - [[Related Configuration]]

    ## Notes
    -
  '';

  # Automatically setup GitHub SSH key on first activation
  home.activation.setupGithubSSH = lib.hm.dag.entryAfter ["writeBoundary"] ''
        SSH_KEY="${userSettings.homeDir}/.ssh/github"
        SSH_PUB="$SSH_KEY.pub"
        NOTICE_FILE="${userSettings.homeDir}/GITHUB_SSH_SETUP.txt"

        if [ ! -f "$SSH_KEY" ]; then
          # Ensure .ssh directory exists with correct permissions
          mkdir -p "${userSettings.homeDir}/.ssh"
          chmod 700 "${userSettings.homeDir}/.ssh"

          # Generate SSH key
          ${pkgs.openssh}/bin/ssh-keygen -t ed25519 -C "dsriggs1@gmail.com" -f "$SSH_KEY" -N "" -q
          chmod 600 "$SSH_KEY"
          chmod 644 "$SSH_PUB"

          # Create notice file with instructions
          cat > "$NOTICE_FILE" << 'NOTICE_EOF'
    ==========================================
       GitHub SSH Key Generated!
    ==========================================

    Your new SSH key has been generated at:
      ~/.ssh/github

    Add this public key to GitHub:
    ------------------------------------------
    NOTICE_EOF
          cat "$SSH_PUB" >> "$NOTICE_FILE"
          cat >> "$NOTICE_FILE" << 'NOTICE_EOF'
    ------------------------------------------

    Next Steps:
    1. Copy the public key above
    2. Visit: https://github.com/settings/ssh/new
    3. Paste the key and give it a title
    4. Click 'Add SSH key'
    5. Test with: ssh -T git@github.com

    After adding to GitHub, push the install's hardware commit
    (install.sh already set the dotfiles remote to SSH):
      cd ~/Github/dotfiles && git push

    Delete this file after completing setup:
      rm ~/GITHUB_SSH_SETUP.txt
    ==========================================
    NOTICE_EOF

          echo "" >&2
          echo "=========================================="
          echo "   GitHub SSH Key Generated!"
          echo "   See ~/GITHUB_SSH_SETUP.txt for details"
          echo "=========================================="
          echo ""
        fi
  '';

  # Clone missing GitHub repositories after login, once the network is up.
  # This is a user service rather than a home.activation step: activation runs early
  # in boot (before the network), and a failed clone there aborted activation before
  # any config files were linked.
  systemd.user.services.clone-github-repos = {
    Unit = {
      Description = "Clone missing GitHub repositories into ~/Github";
      # User units can't wait on the system network-online.target; retry every
      # RestartSec until every repo is cloned (e.g. Wi-Fi set up after first login)
      StartLimitIntervalSec = 0;
    };
    Service = {
      Type = "oneshot";
      Restart = "on-failure";
      RestartSec = 30;
      Environment = "GIT_TERMINAL_PROMPT=0";
      ExecStart = toString (pkgs.writeShellScript "clone-github-repos" ''
        GITHUB_DIR="${userSettings.homeDir}/Github"
        mkdir -p "$GITHUB_DIR"

        repos=(
          "https://github.com/dsriggs1/dotfiles.git"
          "https://github.com/dsriggs1/retrosheet.git"
          "https://github.com/dsriggs1/Resume.git"
          "https://github.com/dsriggs1/Baseball_Project.git"
          "https://github.com/dsriggs1/Rcpp-Library.git"
        )

        failed=0
        for repo in "''${repos[@]}"; do
          repo_name=$(basename "$repo" .git)
          if [ -d "$GITHUB_DIR/$repo_name" ]; then
            continue
          fi
          echo "Cloning $repo_name..."
          if ! ${pkgs.git}/bin/git clone "$repo" "$GITHUB_DIR/$repo_name.tmp"; then
            rm -rf "$GITHUB_DIR/$repo_name.tmp"
            echo "Could not clone $repo_name (will retry)" >&2
            failed=1
            continue
          fi
          mv "$GITHUB_DIR/$repo_name.tmp" "$GITHUB_DIR/$repo_name"
        done
        exit "$failed"
      '');
    };
    Install.WantedBy = ["default.target"];
  };

  home.stateVersion = "23.11";
  programs.home-manager.enable = true;
}
