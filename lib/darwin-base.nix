# Configuration shared by every macOS host in this repository.
{
  hostName,
  primaryUser,
  stateVersion,
}:
{ config, ... }:
{
  networking = {
    inherit hostName;
    computerName = hostName;
    localHostName = hostName;
  };

  users.users.${primaryUser} = {
    name = primaryUser;
    home = "/Users/${primaryUser}";
  };

  # /etc/zshrc runs after ~/.zshenv and before ~/.zshrc. Keep its history path
  # aligned with the Home Manager setting so per-directory-history captures the
  # XDG location when oh-my-zsh loads the plugin.
  programs.zsh.histFile = "${config.users.users.${primaryUser}.home}/.local/share/zsh/zsh_history";

  # Required by the homebrew module: tells it which user runs `brew`.
  system.primaryUser = primaryUser;

  # Baseline for backwards-compatible defaults. Do not change after the first
  # activation unless the consequences are understood.
  system.stateVersion = stateVersion;

  # The Determinate Systems installer manages the daemon and /etc/nix/nix.conf
  # itself, so nix-darwin must not write those. With the official installer,
  # set this to true and enable the nix.settings block instead.
  nix.enable = false;

  # nix.settings = {
  #   experimental-features = [ "nix-command" "flakes" ];
  #   trusted-users = [ "root" "@admin" ];
  #   auto-optimise-store = true;
  # };

}
