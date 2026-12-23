# AGENTS.md

Nix flake managing macOS and NixOS device profiles. Hosts live under `hosts/`;
shared system and Home Manager modules live under `modules/` and `hm-modules/`
with `invesgate.*` namespaces.

## What it does

- Declares hosts, system and Home Manager modules, overlays, packages, and
  maintenance scripts.
- Stores private configuration in SOPS-encrypted documents under
  `secrets/data/` and renders it only at runtime under `/run/secrets/`.

## Rules

- Limit changes to personal machine configuration and infrastructure services.
  Keep guest definitions, workloads and work projects outside this repository.
  Check branch names, commit history and PR text for private project references
  before publishing.
- Keep work in English. Keep READMEs brief; longer notes belong in `.doc/`
  (git-ignored, not encrypted).
- Never commit secrets, decrypted values, SSH private keys, plaintext
  allowed-signers files, hardware models, device identifiers, Tailscale account
  identifiers or email, or plaintext host Git identity/email. Keep SSH keys,
  fingerprints, and host Git configuration in SOPS; render them only at
  runtime and never print decrypted values.
- Keep each host's SSH and Git keys separate; never share private keys across
  hosts or reuse a pair for different roles.
- Public by design: host names, the `jimmoen` account, commit metadata,
  Tailscale MagicDNS names and tailnet-only ports, Homebrew/App Store
  selections, and SSH commit-signing public keys.
- Modules need an `enable` option under `invesgate.*`; language runtimes belong
  to mise, not Nix.
- Use Conventional Commits. Format and verify before presenting changes, and
  build before switching.
- Do not commit without being asked, declare a host without confirming its real
  hostname, claim success without verification output, or push `main` directly.
- Never reintroduce the retired pre-`deck` macOS hostname. Check privacy across
  the full reachable history before publishing.
