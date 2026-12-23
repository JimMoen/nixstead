{
  config,
  lib,
  pkgs,
  primaryUser,
  ...
}:
let
  cfg = config.invesgate.system.libvirt;
in
{
  options.invesgate.system.libvirt.enable = lib.mkEnableOption "libvirt with QEMU/KVM";

  config = lib.mkIf cfg.enable {
    virtualisation.libvirtd = {
      enable = true;
      dbus.enable = config.services.cockpit.enable;
      qemu = {
        package = pkgs.qemu_kvm;
        runAsRoot = false;
      };
    };
    users.users.${primaryUser}.extraGroups = [ "libvirtd" ];

    # Polkit looks up the service account's groups when the D-Bus bridge opens QEMU.
    users.users.libvirtdbus = lib.mkIf config.virtualisation.libvirtd.dbus.enable {
      extraGroups = [ "libvirtd" ];
    };

    # Cockpit Machines uses virt-install and virt-xml to edit domains.
    environment.systemPackages = [ pkgs.virt-manager ];
    services.cockpit.plugins = lib.optional config.services.cockpit.enable pkgs.cockpit-machines;
  };
}
