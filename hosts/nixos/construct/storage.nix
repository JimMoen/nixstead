{ pkgs, ... }:
{
  boot.initrd.luks.devices.cryptroot = {
    device = "/dev/disk/by-partlabel/cryptroot";
    allowDiscards = true;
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

  fileSystems."/home" = {
    device = "/dev/mapper/cryptroot";
    fsType = "btrfs";
    options = [
      "subvol=@home"
      "compress=zstd:3"
      "noatime"
    ];
  };

  fileSystems."/home/jimmoen/.cache" = {
    device = "/dev/mapper/cryptroot";
    fsType = "btrfs";
    options = [
      "subvol=@cache"
      "compress=zstd:1"
      "noatime"
    ];
  };

  fileSystems."/home/jimmoen/.local/share/containers" = {
    device = "/dev/mapper/cryptroot";
    fsType = "btrfs";
    options = [
      "subvol=@containers"
      "compress=zstd:1"
      "noatime"
    ];
  };

  fileSystems."/.snapshots" = {
    device = "/dev/mapper/cryptroot";
    fsType = "btrfs";
    options = [
      "subvol=@snapshots"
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

  # systemd creates nested home mount points as root. Restore ownership before
  # Home Manager and rootless Podman need to write to them.
  systemd.services.construct-home-ownership = {
    description = "Fix ownership of user-owned home mount points";
    wantedBy = [ "multi-user.target" ];
    after = [ "local-fs.target" ];
    before = [ "home-manager-jimmoen.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.coreutils}/bin/chown jimmoen:users /home/jimmoen/.cache /home/jimmoen/.local /home/jimmoen/.local/share /home/jimmoen/.local/share/containers";
    };
  };

  swapDevices = [
    {
      device = "/swap/swapfile";
      size = 40960;
    }
  ];

  # The swapfile was created during installation with
  # `btrfs filesystem mkswapfile --size 40G /swap/swapfile`.
  # 533760 comes from `btrfs inspect-internal map-swapfile -r /swap/swapfile`.
  boot.resumeDevice = "/dev/mapper/cryptroot";
  boot.kernelParams = [ "resume_offset=533760" ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.systemd-boot.configurationLimit = 10;
}
