{
  pkgs,
  inputs,
  ...
}: {
  stylix.targets.zen-browser.profileNames = ["default"];

  programs.zen-browser = {
    enable = true;
    profiles = {
      default = {
        extensions.packages = with inputs.firefox-addons.packages.${pkgs.stdenv.hostPlatform.system}; [
          ublock-origin
          istilldontcareaboutcookies
        ];
        settings = {
          "browser.toolbars.bookmarks.visibility" = "always";
        };
        userChrome = ''
          /* Fix bookmarks toolbar auto-hide issue */
          #zen-appcontent-navbar-container {
            height: var(--zen-toolbar-height) !important;
            opacity: 1 !important;
          }

          #PersonalToolbar {
            opacity: 1 !important;
          }
        '';
        bookmarks = {
          force = true;
          settings = [
            {
              name = "My Toolbar";
              toolbar = true;

              bookmarks = [
                {
                  name = "Nixos Wiki";
                  tags = ["nixos"];
                  keyword = "nixos";
                  url = "https://wiki.nixos.org/wiki/NixOS_Wiki";
                }
                {
                  name = "Jellyfin Server";
                  tags = ["Jellyfin"];
                  keyword = "Jellyfin";
                  url = "http://localhost:8096";
                }

                {
                  name = "Bazarr";
                  tags = ["Bazarr"];
                  keyword = "Bazarr";
                  url = "http://localhost:6767";
                }

                {
                  name = "Lidarr";
                  tags = ["Lidarr"];
                  keyword = "Lidarr";
                  url = "http://localhost:8686";
                }

                {
                  name = "Prowlarr";
                  tags = ["Prowlarr"];
                  keyword = "Prowlarr";
                  url = "http://localhost:9696";
                }

                {
                  name = "Radarr";
                  tags = ["Radarr"];
                  keyword = "Radarr";
                  url = "http://localhost:7878";
                }

                {
                  name = "Sonarr";
                  tags = ["Sonarr"];
                  keyword = "Sonarr";
                  url = "http://localhost:8989";
                }

                {
                  name = "github";
                  tags = ["github"];
                  keyword = "github";
                  url = "https://github.com/";
                }
              ];
            }
          ];
        };
        pins = {
          "nixos-wiki" = {
            url = "https://wiki.nixos.org/wiki/NixOS_Wiki";
            isEssential = true;
            position = 1;
          };
          "jellyfin" = {
            url = "http://localhost:8096";
            isEssential = true;
            position = 2;
          };
          "bazarr" = {
            url = "http://localhost:6767";
            isEssential = true;
            position = 3;
          };
          "lidarr" = {
            url = "http://localhost:8686";
            isEssential = true;
            position = 4;
          };
          "prowlarr" = {
            url = "http://localhost:9696";
            isEssential = true;
            position = 5;
          };
          "radarr" = {
            url = "http://localhost:7878";
            isEssential = true;
            position = 6;
          };
          "sonarr" = {
            url = "http://localhost:8989";
            isEssential = true;
            position = 7;
          };
          "github" = {
            url = "https://github.com/";
            isEssential = true;
            position = 8;
          };
        };
      };
    };
  };
}
