# blackwall

NixOS server profile.

```sh
scripts/switch.sh blackwall
```

## Management

Open the machine's full MagicDNS name over HTTPS on the tailnet.

| Port | Console | Sign in |
| --- | --- | --- |
| 9090 | Cockpit and Virtual Machines | Host account |
| 4466 | Headlamp | Short-lived Kubernetes token with the required RBAC permissions |

K3s requires its dedicated data mount. Its admin kubeconfig stays on the host.
Manage guests and cluster workloads separately from this configuration.
