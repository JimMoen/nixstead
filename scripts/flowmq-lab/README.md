# Local BYOC infrastructure

`invesgate.system.flowmq-lab.enable` starts a single K3s server with containerd on blackwall and installs the QEMU/KVM and cloud-init tools. Guests start on demand. Application images, manifests, credentials and guest software belong to the application repositories.

| Segment | Addressing | Access |
| --- | --- | --- |
| K3s | Pods `10.42.0.0/16`, Services `10.43.0.0/16` | Local admin kubeconfig, CoreDNS and local-path storage |
| Guest LAN | Controller `10.77.0.10`, nodes `10.77.0.11–13` | Direct guest traffic over QEMU multicast on loopback UDP 17700 |
| Guest management | One user-mode NIC per guest | Outbound NAT and host SSH on `127.0.0.1:2220–2223` |
| Cross-segment testing | Controller loopback TCP 18443 | `vm.sh tunnel` forwards to host loopback TCP 18443 |

Check VPN and container routes for overlap. The lab has no physical LAN bridge. It assumes trusted guests and local users. User-mode networking can reach host services. The tunnel exposes one endpoint for testing and provides no tenant isolation.

## Host checks

Verify the dedicated `/var/lib/rancher/k3s` mount and read/write access to `/dev/kvm`. Build the blackwall generation before activation. After activation, check `sudo k3s kubectl get nodes`, `sudo k3s kubectl -n kube-system get pods` and `sudo k3s kubectl get storageclass local-path`. Keep the cluster admin kubeconfig on the host.

## Guests

Run from the repository root. Set `LAB_SSH_KEY` to a dedicated, noninteractive runtime key rendered from SOPS. Set `CLOUD_IMAGE` to a verified standalone amd64 qcow2 image with cloud-init, SSH, sudo and systemd. Preserve the base image and all four overlays under persistent storage outside Git. Each guest gets 2 vCPUs, 4 GiB RAM and a sparse 40 GiB disk.

```bash
vm=scripts/flowmq-lab/vm.sh
"$vm" plan
"$vm" prepare "$CLOUD_IMAGE"
"$vm" start
```

After SSH is ready, check initialization with `"$vm" ssh controller 'cloud-init status --wait'` and LAN reachability with `"$vm" ssh controller 'ping -c 1 10.77.0.11'`. Run `prepare` only once. Use `"$vm" poweroff node1` and `"$vm" start node1` to cycle an individual guest. The default state directory is `$HOME/flowmq-lab/vms`.

To reach a selected K3s Service, run `sudo k3s kubectl -n "$NS" port-forward --address 127.0.0.1 "svc/$SERVICE" "18443:$PORT"` on the host with the namespace, service name and service port supplied by the workload owner. Run `scripts/flowmq-lab/vm.sh tunnel` in a second terminal. Test the endpoint on `127.0.0.1:18443` inside the controller. Stop both forwarders with Ctrl-C. No guest needs a Kubernetes credential.
