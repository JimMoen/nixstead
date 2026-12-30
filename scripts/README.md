# Scripts

Helpers for bootstrapping, switching, secret management, and maintenance.

- `bootstrap.sh`: install prerequisites and perform the first macOS switch
- `switch.sh`: build and activate a host configuration
- `upgrade.sh`: update Nix, Homebrew, App Store, and mise channels on macOS
- `secrets.sh`, `secrets-bootstrap.sh`, `secrets-init.sh`, `op-age-key.sh`,
  `sops-editor.sh`: manage the age identity and SOPS documents
- `doctor.sh`: verify local secret tooling and repository hygiene
- `check-nl-at-eof.sh`: check final newlines in nonempty tracked text files,
  skipping binary files, assets, certificates, and packaged tools
- `watch-install.sh`: monitor a running macOS switch
- `ci-changes.sh`: select flake checks for CI
