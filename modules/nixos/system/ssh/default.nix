# OpenSSH server settings for headless administration.
{
  config,
  lib,
  ...
}:
let
  cfg = config.invesgate.system.ssh;
in
{
  options.invesgate.system.ssh = {
    enable = lib.mkEnableOption "the OpenSSH server";
  };

  config = lib.mkIf cfg.enable {
    services.openssh = {
      enable = true;
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        PermitRootLogin = "no";
        # NixOS hosts authenticate to each other with their own SOPS-rendered
        # file keys. Do not make forwarded Mac agents available on these hosts.
        AllowAgentForwarding = false;
      };
    };
  };
}
