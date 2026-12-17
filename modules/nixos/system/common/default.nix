# Baseline shared by the NixOS machines in this repository.
#
# Hardware, disks, host-specific services, and package pins stay in the host
# files. This module owns only decisions that are the same fleet-wide.
{
  config,
  lib,
  pkgs,
  primaryUser,
  ...
}:
let
  cfg = config.invesgate.system.common;
in
{
  options.invesgate.system.common = {
    enable = lib.mkEnableOption "the common NixOS baseline";
  };

  config = lib.mkIf cfg.enable {
    networking = {
      networkmanager.enable = true;
      firewall = {
        enable = true;
        # Tailscale uses its own policy-routing table. The reverse-path check
        # only consults the main table and would drop tailnet traffic before
        # the interface-specific rules run.
        checkReversePath = false;
      };
    };

    services.tailscale.enable = true;

    users.users.${primaryUser} = {
      linger = true;
      extraGroups = [
        "wheel"
        "networkmanager"
      ];
      subUidRanges = [
        {
          startUid = 100000;
          count = 65536;
        }
      ];
      subGidRanges = [
        {
          startGid = 100000;
          count = 65536;
        }
      ];
    };

    virtualisation = {
      containers.enable = true;
      podman.enable = true;
    };

    environment.systemPackages = [ pkgs.podman-compose ];

    console = {
      font = "ter-118n";
      packages = [ pkgs.terminus_font ];
      keyMap = "dvorak";
      earlySetup = true;
    };

    # keyd handles the physical modifier swaps after userspace starts. The
    # initrd and LUKS prompt only see the Dvorak console keymap above.
    services.keyd = {
      enable = true;
      keyboards.default = {
        ids = [ "*" ];
        settings.main = {
          esc = "capslock";
          capslock = "esc";
          leftcontrol = "leftalt";
          leftmeta = "leftcontrol";
          leftalt = "leftmeta";
        };
      };
    };

    time.timeZone = "Asia/Shanghai";
    i18n.defaultLocale = "en_US.UTF-8";

    services.fstrim.enable = true;
    services.btrfs.autoScrub.enable = true;
    services.smartd.enable = true;

    zramSwap = {
      enable = true;
      memoryPercent = 25;
    };

    services.logind.settings.Login = {
      HandleLidSwitch = "ignore";
      HandleLidSwitchExternalPower = "ignore";
      HandleLidSwitchDocked = "ignore";
    };

    nix.settings.substituters = [
      "https://mirrors.ustc.edu.cn/nix-channels/store"
      "https://cache.nixos.org"
    ];
  };
}
