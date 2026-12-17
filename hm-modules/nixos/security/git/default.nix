{ config, lib, ... }:
let
  cfg = config.invesgate.home.git;
in
{
  config = lib.mkIf cfg.enable {
    # Sign with this host's SOPS-rendered file key.
    programs.git.settings.gpg.ssh.program = "ssh-keygen";
  };
}
