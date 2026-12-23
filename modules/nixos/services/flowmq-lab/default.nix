{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.invesgate.system.flowmq-lab;
in
{
  options.invesgate.system.flowmq-lab.enable = lib.mkEnableOption "local FlowMQ BYOC lab";

  config = lib.mkIf cfg.enable {
    invesgate.system.k3s.enable = true;
    services.k3s.extraKubeletConfig.failSwapOn = false;
    systemd.services.k3s.unitConfig = {
      RequiresMountsFor = "/var/lib/rancher/k3s";
      ConditionPathIsMountPoint = "/var/lib/rancher/k3s";
    };

    networking.networkmanager.unmanaged = [
      "interface-name:cni0"
      "interface-name:flannel.1"
    ];
    networking.firewall.interfaces.cni0.allowedTCPPorts = [ 6443 ];

    environment.systemPackages = with pkgs; [
      cloud-utils
      jq
      openssl
      qemu_kvm
    ];
  };
}
