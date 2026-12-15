{...}: {
  services.openssh = {
    enable = true;
    openFirewall = false; # SSH reachable only over tailscale0 (see tailscale.nix)
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
      AllowUsers = ["sean"];
    };
    # Keep the server's identity in /persist so it survives reboots and
    # clients never see "host key changed"
    hostKeys = [
      {
        path = "/persist/system/etc/ssh/ssh_host_ed25519_key";
        type = "ed25519";
      }
    ];
  };

  users.users.sean.openssh.authorizedKeys.keys = [
    # Phone (Termux) — SHA256:cIcV8TWu5/uHv+y/74KmvwI1HGTGDrFJhMV1FsPnH1A
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHLqccxKP6ocOag6Zq1Z0oxJsBlWj3JyMthEePCRJb2H termux-phone"
  ];
}
