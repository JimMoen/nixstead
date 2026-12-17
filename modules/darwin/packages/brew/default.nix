# Declarative Homebrew: which casks and Mac App Store apps this device wants.
#
# nix-darwin turns these lists into a Brewfile and runs `brew bundle` during
# system activation. Only "which packages" is declared — Homebrew decides
# versions, and casks marked `auto_updates` manage their own updates.
{ config, lib, ... }:
let
  cfg = config.invesgate.system.brew;
in
{
  options.invesgate.system.brew = {
    enable = lib.mkEnableOption "declarative Homebrew management";

    casks = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [
        "kitty"
        "slack"
      ];
      description = "Homebrew casks to install. See https://formulae.brew.sh/cask/.";
    };

    masApps = lib.mkOption {
      type = lib.types.attrsOf lib.types.ints.positive;
      default = { };
      example = {
        LocalSend = 1661733229;
      };
      description = ''
        Mac App Store applications, keyed by name with the numeric App Store id
        as value. Backed by `mas` (https://github.com/mas-cli/mas), which
        requires being signed in to the App Store.
      '';
    };

    taps = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Additional Homebrew taps.";
    };

    brews = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [
        "git-delta"
        "jq"
      ];
      description = ''
        Homebrew formulae to install. These end up in `/opt/homebrew/bin`,
        which is on PATH for interactive shells and (via `/etc/paths.d/homebrew`)
        for GUI applications.
      '';
    };

  };

  config = lib.mkIf cfg.enable {
    homebrew = {
      enable = true;

      # `brew bundle` must run as the primary user, not as root.
      user = config.system.primaryUser;

      # Puts /opt/homebrew/bin and /opt/homebrew/sbin on PATH for interactive
      # shells. See the zshIntegration option for why this cannot be left out.
      enableZshIntegration = true;

      onActivation = {
        # Never let an activation surprise us by upgrading things. Upgrades are
        # an explicit, separate action.
        autoUpdate = false;
        upgrade = false;

        cleanup = "none";
      };

      inherit (cfg) taps masApps;

      # Plain formulae (as opposed to casks or Mac App Store apps).
      inherit (cfg) brews;

      # nix-darwin expects an attrset per cask so it can attach options such as
      # `trusted`; a plain list of names is what hosts actually write.
      casks = map (name: { inherit name; }) cfg.casks;

      global = {
        brewfile = true;
      };
    };
  };
}
