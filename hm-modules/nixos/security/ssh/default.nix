# NixOS uses its own SOPS-rendered file keys. Do not inherit a stale forwarded
# agent socket from an earlier session.
{ config, lib, ... }:
let
  cfg = config.invesgate.home.ssh;
in
{
  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      # NixOS hosts use local SOPS-rendered file keys exclusively.
      programs.ssh.settings."*".IdentityAgent = "none";
    })
    (lib.mkIf (cfg.enable && config.invesgate.home.zsh.enable) {
      # Drop an inherited SSH_AUTH_SOCK when the socket no longer exists.
      programs.zsh.envExtra = lib.mkAfter ''
        if [[ -n ''${SSH_AUTH_SOCK:-} && ! -S "$SSH_AUTH_SOCK" ]]; then
          unset SSH_AUTH_SOCK
        fi
      '';
    })
  ];
}
