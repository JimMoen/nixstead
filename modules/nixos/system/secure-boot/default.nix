# Lanzaboote Secure Boot support.
#
# Key generation and firmware enrollment stay manual. This module only wires
# the signed boot chain into NixOS and keeps the generation count within the
# small ESP on the current laptops.
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.invesgate.system.secureBoot;
in
{
  imports = [ inputs.lanzaboote.nixosModules.lanzaboote ];

  options.invesgate.system.secureBoot = {
    enable = lib.mkEnableOption "Lanzaboote Secure Boot";

    configurationLimit = lib.mkOption {
      type = lib.types.ints.positive;
      default = 5;
      description = "Maximum number of signed generations kept on the ESP.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.boot.loader.efi.canTouchEfiVariables;
        message = "invesgate.system.secureBoot requires writable EFI variables";
      }
    ];

    # Lanzaboote replaces systemd-boot's NixOS boot entries with signed UKIs.
    boot.loader.systemd-boot.enable = lib.mkForce false;
    # Do not install optional unsigned EFI tools alongside a signed chain.
    boot.loader.systemd-boot.edk2-uefi-shell.enable = lib.mkForce false;
    boot.loader.systemd-boot.memtest86.enable = lib.mkForce false;
    boot.loader.systemd-boot.netbootxyz.enable = lib.mkForce false;
    boot.loader.efi.canTouchEfiVariables = true;
    boot.lanzaboote = {
      enable = true;
      pkiBundle = "/var/lib/sbctl";
      inherit (cfg) configurationLimit;
    };

    environment.systemPackages = [ pkgs.sbctl ];
  };
}
