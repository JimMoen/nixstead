# deck

macOS daily driver managed with nix-darwin and Home Manager.

```sh
nix build .#darwinConfigurations.deck.system
scripts/switch.sh deck
```

For a fresh machine, run `scripts/bootstrap.sh --dry-run` first.
