# Build infrastructure for the headless development host.
#
# Language runtimes are installed by mise. This module only provides the
# compilers, build tools, and cache binary that projects expect on PATH.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.invesgate.system.dev;
in
{
  options.invesgate.system.dev = {
    enable = lib.mkEnableOption "development build infrastructure";

    full = lib.mkEnableOption "the optional native compilation and profiling toolchain";
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages =
      with pkgs;
      [ sccache ]
      ++ lib.optionals cfg.full [
        clang
        cmake
        flamegraph
        gcc
        meson
        ninja
        perf
        pkg-config
        sccache
      ];

    # Many language tools and prebuilt binaries expect a conventional dynamic
    # loader. nix-ld supplies it without adding language runtimes to Nix.
    programs.nix-ld.enable = cfg.full;
  };
}
