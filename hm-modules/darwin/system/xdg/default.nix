# macOS-specific XDG overrides for Homebrew and Colima.
{ config, lib, ... }:
let
  cfg = config.invesgate.home.xdg;
in
{
  config = lib.mkIf cfg.enable {
    home.sessionVariables = {
      COLIMA_HOME = "${config.xdg.dataHome}/colima";
      HOMEBREW_CACHE = "${config.xdg.cacheHome}/homebrew";
      HOMEBREW_LOGS = "${config.xdg.stateHome}/homebrew/logs";
    };
  };
}
