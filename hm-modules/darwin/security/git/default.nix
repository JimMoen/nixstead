{ config, lib, ... }:
let
  cfg = config.invesgate.home.git;
in
{
  config = lib.mkIf cfg.enable {
    programs.git.settings.gpg.ssh.program =
      if cfg.keyPath != null then
        "ssh-keygen"
      else
        "/Applications/1Password.app/Contents/MacOS/op-ssh-sign";
  };
}
