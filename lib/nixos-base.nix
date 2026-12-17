# Configuration shared by every NixOS host in this repository.
{
  hostName,
  primaryUser,
  stateVersion,
}:
{ pkgs, ... }:
{
  networking.hostName = hostName;

  users.users.${primaryUser} = {
    isNormalUser = true;
    home = "/home/${primaryUser}";
    shell = pkgs.zsh;
  };

  programs.zsh.enable = true;

  # Run sops-nix as a systemd service so secrets are installed after
  # local-fs.target has mounted /home. The activation-script mode runs too
  # early for manifests that reference files under /home.
  sops.useSystemdActivation = true;

  nixpkgs.config.allowUnfree = true;

  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    trusted-users = [ "@wheel" ];
    auto-optimise-store = true;
  };

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };

  environment.systemPackages = with pkgs; [
    btrfs-progs
    curl
    git
    htop
    vim
  ];

  system.stateVersion = stateVersion;
}
