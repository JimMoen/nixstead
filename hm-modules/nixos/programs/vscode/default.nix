# Visual Studio Code on NixOS.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.invesgate.home.vscode;
in
{
  options.invesgate.home.vscode = {
    enable = lib.mkEnableOption "Visual Studio Code";
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ pkgs.vscode ];
  };
}
