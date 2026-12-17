# XDG base directories and application-specific path overrides.
#
# macOS applications still default to $HOME and ~/Library. This module makes
# CLI tools use the XDG layout and provides the standard variables that
# libraries such as Electron, Rust, and Cargo consult before falling back.
{ config, lib, ... }:
let
  cfg = config.invesgate.home.xdg;
  cacheHome = config.xdg.cacheHome;
  configHome = config.xdg.configHome;
  dataHome = config.xdg.dataHome;
  stateHome = config.xdg.stateHome;
in
{
  options.invesgate.home.xdg = {
    enable = lib.mkEnableOption "XDG base directory defaults";
  };

  config = lib.mkIf cfg.enable {
    xdg.enable = true;

    home.sessionVariables = {
      XDG_CONFIG_HOME = configHome;
      XDG_CACHE_HOME = cacheHome;
      XDG_DATA_HOME = dataHome;
      XDG_STATE_HOME = stateHome;

      # Tools with their own configurable state directories.
      BUN_INSTALL = "${dataHome}/bun";
      CARGO_HOME = "${dataHome}/cargo";
      CODEX_HOME = "${dataHome}/codex";
      DOCKER_CONFIG = "${configHome}/docker";
      NPM_CONFIG_CACHE = "${cacheHome}/npm";
      NPM_CONFIG_USERCONFIG = "${configHome}/npm/npmrc";
      PIP_CACHE_DIR = "${cacheHome}/pip";
      RUSTUP_HOME = "${dataHome}/rustup";
      UV_CACHE_DIR = "${cacheHome}/uv";

      # Keep generated shell and pager state out of $HOME.
      LESSHISTFILE = "${stateHome}/lesshst";
      ZSH_COMPDUMP = "${cacheHome}/zsh/zcompdump";
    };

    xdg.cacheFile."zsh/.keep".text = "";
    xdg.stateFile."vim/.keep".text = "";

    # Vim reads ~/.viminfo by default. Point it at XDG state instead.
    xdg.configFile."vim/vimrc".text = ''
      set viminfo+=n${stateHome}/vim/viminfo
    '';
  };
}
