# Secrets

SOPS-encrypted YAML documents live in `data/`. `.sops.yaml` maps each document
to the minimum set of age recipients: the operator recovery identity and the
hosts that need the document.

Host Git identity, signing keys, SSH keys, and Tailscale account principals are
stored here and rendered at activation under `/run/secrets/` (including
`/run/secrets/rendered/`). Never commit decrypted copies or print decrypted
values.

## Commands

```sh
scripts/secrets.sh secrets/data/<name>.sops.yaml
scripts/secrets.sh updatekeys secrets/data/<name>.sops.yaml
scripts/doctor.sh
```

## Setup and recovery

- Fetch the operator age identity from 1Password with `scripts/op-age-key.sh`.
- Restore a passphrase-encrypted recovery bundle with
  `scripts/secrets-bootstrap.sh --bundle <path>`.
- Generate a new recovery identity with `scripts/secrets-init.sh`.
- Store the recovery bundle and its passphrase separately in 1Password.
- To add a document, add its creation rule to `.sops.yaml`, encrypt with
  `sops --config .sops.yaml`, then remove the plaintext file immediately.
