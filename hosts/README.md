# Hosts

Device profiles are discovered from this directory. Each host lives in its own
subdirectory with a `default.nix` manifest and host-specific modules.

- `darwin/`: macOS hosts built with nix-darwin
- `nixos/`: NixOS hosts

The shared builders are in `lib/mk-system.nix`. Adding a host means adding a
directory under the matching platform.
