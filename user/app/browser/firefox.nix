{
  pkgs,
  inputs,
  ...
}: {
  stylix.targets.firefox.profileNames = ["default"];

  programs.firefox = {
    # Pin legacy default (changed in home-manager 26.05)
    configPath = ".mozilla/firefox";
    enable = true;
    profiles = {
      default = {
        extensions.packages = with inputs.firefox-addons.packages.${pkgs.stdenv.hostPlatform.system}; [
          ublock-origin
          istilldontcareaboutcookies
        ];
        settings = {
          "browser.toolbars.bookmarks.visibility" = "always";

          # Route all traffic through Gluetun's HTTP proxy
          "network.proxy.type" = 1;
          "network.proxy.http" = "127.0.0.1";
          "network.proxy.http_port" = 8888;
          "network.proxy.ssl" = "127.0.0.1";
          "network.proxy.ssl_port" = 8888;
          # Exclude local services from the proxy
          "network.proxy.no_proxies_on" = "localhost, 127.0.0.1";

          # Prevent WebRTC from leaking real IP
          "media.peerconnection.enabled" = false;
        };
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
                  name = "Seerr";
                  tags = ["Seerr"];
                  keyword = "Seerr";
                  url = "http://localhost:5055";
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
      };
    };
  };
}
