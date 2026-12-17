# Centralizes packages that intentionally track nixpkgs-unstable.
#
# Host package sets stay on their release branches. Only the packages listed
# here cross the package-set boundary, so an unstable input update cannot
# silently move system services or unrelated tools. Consumers use `pkgs.*`;
# do not import nixpkgs-unstable from a host or Home Manager module.
#
# Add a package here only when its release-branch version is too old for a
# concrete use. Only leaf packages belong here: overriding a build tool or
# library makes every dependent resolve to an uncached hybrid derivation when
# the unstable stdenv differs from the release branch.
# The unstable package set is evaluated once per host overlay instance, and
# only the selected attributes are exposed.
{ inputs, lib }:
final: prev:
let
  unstablePkgs = import inputs.nixpkgs-unstable {
    system = prev.stdenv.hostPlatform.system;
    config = final.config;
  };

  packageNames = [
    # Interactive tools shared by Darwin and NixOS.
    "fastfetch"
    "fzf"
    "zoxide"
  ]
  ++ lib.optionals prev.stdenv.hostPlatform.isLinux [
    # NixOS headless CLI tools.
    "_7zz"
    "atop"
    "cabextract"
    "delta"
    "inxi"
    "iotop"
    "lsof"
    "lrzip"
    "lzop"
    "netcat-openbsd"
    "ouch"
    "trash-cli"
    "ueberzugpp"
    "unar"
    "unrar"
    "yq-go"

    # NixOS network services.
    "metacubexd"
    "sing-box"
    "tailscale"

    # Codex is covered by the pinned revision. Give it a dedicated overlay
    # again only if upstream starts lagging behind releases.
    "codex"

    # The release branch predates Linux 7.3.9, which both NixOS hosts run.
    "linuxPackages_latest"
  ];
in
lib.genAttrs packageNames (name: unstablePkgs.${name})
