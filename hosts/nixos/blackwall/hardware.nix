# Hardware facts for this host, collected from the NixOS 26.11
# Live environment on 2026-12-07.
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
    "thunderbolt"
    "nvme"
    "uas"
    "sd_mod"
  ];
  boot.initrd.kernelModules = [ ];
  boot.kernelModules = [ "kvm-intel" ];
  boot.extraModulePackages = [ ];

  # GPU support is sensitive to the kernel version. The Live environment
  # already boots linuxPackages_latest and selects i915 for this GPU. Keep
  # i915, which is the stable choice for this headless host, and prevent the
  # less stable xe driver from claiming the device.
  boot.kernelPackages = lib.mkDefault pkgs.linuxPackages_latest;
  boot.kernelParams = [ "i915.force_probe=7d51" ];
  boot.blacklistedKernelModules = [ "xe" ];

  hardware.cpu.intel.updateMicrocode = lib.mkDefault true;
  hardware.enableRedistributableFirmware = true;
  hardware.graphics.enable = true;

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
}
