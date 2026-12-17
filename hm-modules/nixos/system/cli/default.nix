# CLI tools for the headless NixOS profile.
#
# Keep this set separate from the generic macOS packages: the Mac already gets
# several of these from Homebrew or its GUI applications.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.invesgate.home.cli;

  # Keep the NixOS base on its stable release for kernel and system services.
  # Leaf CLI packages that intentionally track unstable are selected in
  # overlays/20-unstable-packages. This profile still refers to `pkgs` so the
  # package source stays centralized.
in
{
  options.invesgate.home.cli = {
    enable = lib.mkEnableOption "headless CLI tools";
  };

  config = lib.mkIf cfg.enable {
    home.packages =
      (with pkgs; [
        _7zz
        atop
        bc
        cabextract
        cpio
        delta
        inetutils
        inxi
        iotop
        jq
        lsof
        lrzip
        lzop
        net-tools
        netcat-openbsd
        ouch
        shellcheck
        trash-cli
        ueberzugpp
        unar
        unrar
        unzip
        wget
        yq-go
        zip
      ])
      ++ [ pkgs.codex ];

    # User shells and mise builds use sccache. Nix's own builds run in a
    # sandbox and do not inherit these session variables.
    home.sessionVariables = {
      SCCACHE_DIR = "${config.xdg.cacheHome}/sccache";
      SCCACHE_CACHE_SIZE = "50G";
      RUSTC_WRAPPER = "sccache";
    };
  };
}
