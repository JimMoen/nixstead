# System preferences managed declaratively.
#
# Only stable settings are listed here. Finder view state and window geometry
# change too often to be useful in a reproducible configuration.
{ config, lib, ... }:
let
  cfg = config.invesgate.system.defaults;
in
{
  options.invesgate.system.defaults = {
    enable = lib.mkEnableOption "declarative system preferences";
  };

  config = lib.mkIf cfg.enable {
    system.defaults = {
      NSGlobalDomain = {
        # Finder
        AppleShowAllExtensions = true;

        # Full keyboard access: Tab reaches every control.
        AppleKeyboardUIMode = 2;

        AppleInterfaceStyleSwitchesAutomatically = true;
      };

      dock = {
        magnification = false;
        autohide = false;
        mineffect = "genie";
        minimize-to-application = true;
        expose-group-apps = true;
        tilesize = 49;
      };

      menuExtraClock = {
        IsAnalog = false;
        ShowAMPM = true;
        ShowDate = 1;
        ShowDayOfWeek = true;
        ShowSeconds = true;
      };

      # Stage Manager.
      WindowManager = {
        GloballyEnabled = true;
        AutoHide = false;
        StageManagerHideWidgets = true;
        EnableStandardClickToShowDesktop = false;
      };
    };

    # No .DS_Store files on network volumes.
    system.defaults.CustomUserPreferences."com.apple.desktopservices" = {
      DSDontWriteNetworkStores = true;
    };
  };
}
