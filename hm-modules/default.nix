# Aggregates every domain directory under hm-modules/<platform>/ into a single
# importable Home Manager module.
{ lib }:
let
  mkModule = paths: { imports = paths; };

  paths = rec {
    generic = lib.invesgate.getFolderPaths ./generic;
    darwin = generic ++ lib.invesgate.getFolderPaths ./darwin;
    nixos = generic ++ lib.invesgate.getFolderPaths ./nixos;
  };
in
builtins.mapAttrs (_: mkModule) paths
