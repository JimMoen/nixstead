# Hardware facts for this host, generated from the NixOS 26.05
# installer.
{
  lib,
  modulesPath,
  pkgs,
  ...
}:
{
  imports = [ (modulesPath + "/installer/scan/not-detected.nix") ];

  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "ahci"
    "uas"
    "sd_mod"
    "rtsx_pci_sdmmc"
  ];
  # Load i915 in the initrd so it owns the framebuffer before stage-2
  # systemd-vconsole-setup runs. Otherwise the stage-2 driver switch resets
  # the console font.
  boot.initrd.kernelModules = [ "i915" ];

  # i915 resets the console when it takes over fbcon. Reapply the configured
  # font after module loading so the LUKS prompt uses the same font as the
  # rest of the boot.
  boot.initrd.systemd.services.systemd-vconsole-setup = {
    overrideStrategy = "asDropin";
    after = [ "systemd-modules-load.service" ];
  };

  boot.kernelModules = [ "kvm-intel" ];
  boot.extraModulePackages = [ ];
  boot.kernelPackages = lib.mkDefault pkgs.linuxPackages_latest;

  # Avoid Coffee Lake idle/PSR/DC5 hard lockups (Ubuntu #2174549).
  boot.kernelParams = [
    "i915.enable_psr=0"
    "intel_idle.max_cstate=4"
  ];

  hardware.cpu.intel.updateMicrocode = lib.mkDefault true;
  hardware.enableRedistributableFirmware = true;
  hardware.graphics.enable = true;

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
}
