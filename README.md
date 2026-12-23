# Nixstead

Nix flake for managing my macOS and NixOS device profiles and host infrastructure.
Guest definitions and workloads are managed separately.

## Layout

- [`hosts/`](hosts/README.md): device profiles
- [`modules/`](modules/README.md): system modules
- [`hm-modules/`](hm-modules/README.md): Home Manager modules
- [`secrets/`](secrets/README.md): SOPS-encrypted secrets
- [`overlays/`](overlays/README.md): package overlays
- [`packages/`](packages/README.md): local packages
- [`scripts/`](scripts/README.md): bootstrap, switch, and maintenance helpers
- [`config/`](config/README.md): application configuration
- [`lib/`](lib/README.md): shared flake helpers

## Commands

```sh
nix fmt
nix flake check
nix build .#darwinConfigurations.<host>.system
nix build .#nixosConfigurations.<host>.config.system.build.toplevel
scripts/switch.sh [<host>]
scripts/bootstrap.sh --dry-run
scripts/upgrade.sh --dry-run
```

`scripts/switch.sh` builds before activating. Flakes only see tracked files, so
run `git add` before evaluating new files.

## Flake updates

Scheduled workflows update `flake.lock` through pull requests. Release tags
and branch versions are updated manually.

See the README in each directory and [`AGENTS.md`](AGENTS.md) for working rules.
