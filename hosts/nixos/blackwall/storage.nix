{
  config,
  pkgs,
  primaryUser,
  ...
}:
let
  home = config.users.users.${primaryUser}.home;
in
{
  # Two independent LUKS2/Btrfs pools. NixOS 26.11 uses the systemd stage 1
  # and opens both containers there; they remain separate pools so neither
  # disk is a member of the other's filesystem.
  boot.initrd.luks.devices = {
    cryptroot = {
      device = "/dev/disk/by-partlabel/cryptroot";
      allowDiscards = true;
    };
    crypthome = {
      device = "/dev/disk/by-partlabel/crypthome";
      allowDiscards = true;
    };
  };

  fileSystems."/" = {
    device = "/dev/mapper/cryptroot";
    fsType = "btrfs";
    options = [
      "subvol=@"
      "compress=zstd:3"
      "noatime"
    ];
  };

  fileSystems."/nix" = {
    device = "/dev/mapper/cryptroot";
    fsType = "btrfs";
    options = [
      "subvol=@nix"
      "compress=zstd:3"
      "noatime"
    ];
    neededForBoot = true;
  };

  fileSystems."/var" = {
    device = "/dev/mapper/cryptroot";
    fsType = "btrfs";
    options = [
      "subvol=@var"
      "compress=zstd:1"
      "noatime"
    ];
    neededForBoot = true;
  };

  fileSystems."/var/log" = {
    device = "/dev/mapper/cryptroot";
    fsType = "btrfs";
    options = [
      "subvol=@log"
      "compress=zstd:1"
      "noatime"
    ];
  };

  fileSystems."/.snapshots" = {
    device = "/dev/mapper/cryptroot";
    fsType = "btrfs";
    options = [
      "subvol=@snapshots-root"
      "compress=zstd:1"
      "noatime"
    ];
  };

  fileSystems."/swap" = {
    device = "/dev/mapper/cryptroot";
    fsType = "btrfs";
    options = [
      "subvol=@swap"
      "compress=no"
      "noatime"
    ];
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-partlabel/ESP";
    fsType = "vfat";
    options = [
      "fmask=0077"
      "dmask=0077"
    ];
  };

  fileSystems."/home" = {
    device = "/dev/mapper/crypthome";
    fsType = "btrfs";
    options = [
      "subvol=@home"
      "compress=zstd:3"
      "noatime"
    ];
  };

  fileSystems."${home}/Code" = {
    device = "/dev/mapper/crypthome";
    fsType = "btrfs";
    options = [
      "subvol=@code"
      "compress=zstd:3"
      "noatime"
    ];
  };

  fileSystems."${home}/.cache" = {
    device = "/dev/mapper/crypthome";
    fsType = "btrfs";
    options = [
      "subvol=@cache"
      "compress=zstd:1"
      "noatime"
    ];
  };

  fileSystems."${home}/.local/share/containers" = {
    device = "/dev/mapper/crypthome";
    fsType = "btrfs";
    options = [
      "subvol=@containers"
      "compress=no"
      "noatime"
    ];
  };

  fileSystems."${builtins.dirOf home}/.snapshots" = {
    device = "/dev/mapper/crypthome";
    fsType = "btrfs";
    options = [
      "subvol=@snapshots-home"
      "compress=zstd:1"
      "noatime"
    ];
  };

  fileSystems."/var/lib/rancher/k3s" = {
    device = "/dev/mapper/crypthome";
    fsType = "btrfs";
    options = [
      "subvol=@k3s"
      "compress=zstd:1"
      "noatime"
    ];
  };

  # The swapfile is created during installation with
  # `btrfs filesystem mkswapfile`; do not let the generic swapfile activation
  # create a compressed non-NOCOW file on Btrfs.
  swapDevices = [ { device = "/swap/swapfile"; } ];

  # systemd creates nested mount points as root. Restore ownership before
  # Home Manager and rootless Podman need to write to them.
  systemd.services.blackwall-home-ownership = {
    description = "Fix ownership of user-owned home mount points";
    wantedBy = [ "multi-user.target" ];
    after = [ "local-fs.target" ];
    before = [ "home-manager-${primaryUser}.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.coreutils}/bin/chown ${primaryUser}:users ${home}/Code ${home}/.cache ${home}/.local ${home}/.local/share ${home}/.local/share/containers";
    };
  };

  # Do not add boot.resumeDevice or resume_offset until hibernation has been
  # tested. A stale offset points at the wrong blocks after a rebuild.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.systemd-boot.configurationLimit = 10;
}
