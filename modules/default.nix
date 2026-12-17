# Aggregates every domain directory under modules/<platform>/ into a single
# importable module. Each domain owns another aggregator for its modules, so
# the tree can grow without making hosts or this file list every feature.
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
