{...}: {
  programs.ssh = {
    enable = true;

    # Legacy home-manager defaults are deprecated; declare them explicitly
    # under "*" so the generated ~/.ssh/config stays identical.
    enableDefaultConfig = false;

    settings = {
      "github.com" = {
        HostName = "github.com";
        IdentityFile = "~/.ssh/github";
        IdentitiesOnly = true;
      };

      # Ann's laptop
      "Ann-laptop" = {
        HostName = "192.168.1.238";
        User = "sean";
        IdentityFile = "~/.ssh/id_ed25519";
      };

      # Sean's work machine
      "sean-work" = {
        HostName = "192.168.1.146";
        User = "sean";
        IdentityFile = "~/.ssh/id_ed25519";
      };

      "*" = {
        ForwardAgent = false;
        AddKeysToAgent = "no";
        Compression = false;
        ServerAliveInterval = 0;
        ServerAliveCountMax = 3;
        HashKnownHosts = false;
        UserKnownHostsFile = "~/.ssh/known_hosts";
        ControlMaster = "no";
        ControlPath = "~/.ssh/master-%r@%n:%p";
        ControlPersist = "no";
      };
    };
  };
}
