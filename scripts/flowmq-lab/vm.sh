#!/usr/bin/env bash
set -euo pipefail
umask 077

root=${FLOWMQ_LAB:-$HOME/flowmq-lab}/vms
case "$root" in
  /*,*) echo "QEMU paths must not contain commas" >&2; exit 2 ;;
  /*) ;;
  *) echo "Use an absolute FLOWMQ_LAB path" >&2; exit 2 ;;
esac

select_vm() {
  case "$1" in
    controller) index=0 ;;
    node[123]) index=${1#node} ;;
    *) echo "Use controller, node1, node2 or node3" >&2; exit 2 ;;
  esac
  name=$1
  dir="$root/$name"
  port=$((2220 + index))
  address="10.77.0.$((10 + index))"
  wan_mac="52:54:00:77:01:0$index"
  lan_mac="52:54:00:77:02:0$index"
}

prepare() {
  local image public_key
  image=$(realpath -e "$1")
  qemu-img info --output=json "$image" |
    jq -e '.format == "qcow2" and .["virtual-size"] <= 42949672960 and (has("backing-filename") | not)' >/dev/null ||
    { echo "Expected a standalone qcow2 cloud image no larger than 40 GiB" >&2; exit 1; }
  public_key=$(ssh-keygen -y -f "${LAB_SSH_KEY:?set a dedicated runtime lab SSH key}" | cut -d ' ' -f 1,2)
  [[ ! -e $root ]] || { echo "Refusing to replace $root" >&2; exit 1; }
  mkdir -p "$(dirname "$root")"
  mkdir "$root"
  for guest in controller node1 node2 node3; do
    select_vm "$guest"
    mkdir "$dir"
    printf 'instance-id: byoc-%s\nlocal-hostname: %s\n' "$name" "$name" > "$dir/meta-data"
    cat > "$dir/user-data" <<EOF
#cloud-config
users:
  - name: lab
    sudo: ALL=(ALL) NOPASSWD:ALL
    lock_passwd: true
    shell: /bin/bash
    ssh_authorized_keys:
      - $public_key
ssh_pwauth: false
disable_root: true
ssh_quiet_keygen: true
ssh:
  emit_keys_to_console: false
EOF
    cat > "$dir/network-config" <<EOF
version: 2
ethernets:
  wan:
    match: {macaddress: "$wan_mac"}
    dhcp4: true
  lan:
    match: {macaddress: "$lan_mac"}
    dhcp4: false
    addresses: [$address/24]
EOF
    cloud-localds -N "$dir/network-config" "$dir/seed.iso" "$dir/user-data" "$dir/meta-data"
    qemu-img create -q -f qcow2 -F qcow2 -b "$image" "$dir/disk.qcow2" 40G
  done
}

start_vm() {
  [[ -c /dev/kvm && -r /dev/kvm && -w /dev/kvm ]] ||
    { echo "KVM unavailable in this session" >&2; exit 1; }
  [[ -s $dir/disk.qcow2 && -s $dir/seed.iso ]] ||
    { echo "Prepare the VM disks first" >&2; exit 1; }
  if [[ -s $dir/qemu.pid ]] && kill -0 "$(cat "$dir/qemu.pid")" 2>/dev/null; then
    echo "Check $dir/qemu.pid before starting another process" >&2
    exit 1
  fi
  qemu-system-x86_64 -name "byoc-$name" -enable-kvm -cpu host -smp 2 -m 4096 \
    -drive "file=$dir/disk.qcow2,if=virtio,format=qcow2" \
    -drive "file=$dir/seed.iso,if=virtio,format=raw,readonly=on" \
    -netdev "user,id=wan,hostfwd=tcp:127.0.0.1:$port-:22" \
    -device "virtio-net-pci,netdev=wan,mac=$wan_mac" \
    -netdev "socket,id=lan,mcast=230.0.77.1:17700,localaddr=127.0.0.1" \
    -device "virtio-net-pci,netdev=lan,mac=$lan_mac" \
    -display none -monitor none -serial "file:$dir/serial.log" \
    -daemonize -pidfile "$dir/qemu.pid"
  echo "$name booting, SSH 127.0.0.1:$port"
}

connection() {
  select_vm "$1"
  [[ -d $dir ]] || { echo "Unknown lab directory $dir" >&2; exit 1; }
  auth=(-F /dev/null -i "${LAB_SSH_KEY:?set a dedicated runtime lab SSH key}"
    -o BatchMode=yes -o ConnectTimeout=8 -o IdentitiesOnly=yes -o ForwardAgent=no
    -o StrictHostKeyChecking=accept-new -o "UserKnownHostsFile=$dir/known_hosts")
}

case "${1:-plan}" in
  plan)
    for guest in controller node1 node2 node3; do
      select_vm "$guest"
      printf '%-12s LAN %-12s SSH 127.0.0.1:%d  %s\n' "$name" "$address" "$port" "$dir"
    done
    ;;
  prepare) prepare "${2:?provide the absolute path to the qcow2 cloud image}" ;;
  start)
    [[ $# -le 2 ]] || { echo "Usage: $0 start [VM]" >&2; exit 2; }
    if [[ $# == 2 ]]; then
      select_vm "$2"
      start_vm
    else
      for guest in controller node1 node2 node3; do select_vm "$guest"; start_vm; done
    fi
    ;;
  ssh|copy|poweroff)
    action=$1
    connection "${2:?provide a VM name}"
    shift 2
    case "$action" in
      ssh) exec ssh "${auth[@]}" -p "$port" lab@127.0.0.1 "$@" ;;
      copy) exec scp "${auth[@]}" -P "$port" -- "$@" lab@127.0.0.1: ;;
      poweroff) exec ssh "${auth[@]}" -p "$port" lab@127.0.0.1 sudo systemctl --no-block poweroff ;;
    esac
    ;;
  tunnel)
    connection controller
    exec ssh "${auth[@]}" -p "$port" -NT -o ExitOnForwardFailure=yes \
      -R 127.0.0.1:18443:127.0.0.1:18443 lab@127.0.0.1
    ;;
  *) echo "Usage: $0 plan | prepare IMAGE | start [VM] | ssh VM [COMMAND] | copy VM FILE... | poweroff VM | tunnel" >&2; exit 2 ;;
esac
