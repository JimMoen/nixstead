# Editor integration shared by Darwin and NixOS.
{ config, lib, ... }:
let
  cfg = config.invesgate.home.editor;
in
{
  options.invesgate.home.editor = {
    enable = lib.mkEnableOption "editor integration";

    sopsEditor = lib.mkOption {
      type = lib.types.str;
      default = "code --wait";
      description = "Editor command used by SOPS.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.sessionVariables.SOPS_EDITOR = cfg.sopsEditor;
  };
}
