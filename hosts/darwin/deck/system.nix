{
  config,
  pkgs,
  primaryUser,
  ...
}:
{
  # Every feature that is shared across devices lives in modules/darwin and is
  # turned on here.
  invesgate.system = {
    brew = {
      enable = true;
    };

    pam.enable = true;
    defaults.enable = true;
    fonts.enable = true;
    secrets = {
      enable = true;
      ageKeyFile = "${config.users.users.${primaryUser}.home}/.config/sops/age/keys.txt";
      gitPublicKeyFile = "/Users/jimmoen/Code/Repos/github.com/JimMoen/nixstead/secrets/data/git-deck.sops.yaml";
    };

    # Applications that only ship as .pkg installers, or that no cask declares.
    # A pkg cask would need an interactive sudo prompt the activation cannot
    # provide. See modules/darwin/packages/pkg-apps.
    pkgApps = {
      enable = true;
      packages = [
        {
          name = "Squirrel";
          version = "1.1.2";
          url = "https://github.com/rime/squirrel/releases/download/1.1.2/Squirrel-1.1.2.pkg";
          sha256 = "614746013212937623d5bbab9901e9c43d1ec937aa32307d6b6092a05e308287";
          appPath = "/Library/Input Methods/Squirrel.app";
        }
      ];
    };
  };

  # Home Manager configuration for the primary user.
  home-manager.users.jimmoen = {
    invesgate.home = {
      xdg.enable = true;
      brew = {
        enable = true;
        httpProxy = "http://127.0.0.1:7890";
        allProxy = "socks5h://127.0.0.1:7890";
        noProxy = [
          "localhost"
          "127.0.0.1"
          ".ts.net"
        ];
      };
      packages.enable = true;
      darwinPackages.enable = true;
      filee.enable = true;
      yazi.enable = true;
      mise.enable = true;
      editor.enable = true;
      rex.enable = true;
      zsh = {
        enable = true;
        omzTheme = "amuse";
      };
      kitty.enable = true;
      karabiner.enable = true;
      shortcuts.enable = true;
      vicinae.enable = true;
      git = {
        enable = true;
        httpProxy = "socks5h://127.0.0.1:7890";
        keyPath = "/run/secrets/git-public-key";
      };
      ssh = {
        enable = true;
        proxy = "127.0.0.1:7890";
        keyPath = "/run/secrets/git-public-key";
        privateConfigFile = ../../../secrets/data/ssh-deck.sops.yaml;
      };
    };
  };

  environment.systemPackages = with pkgs; [
    vim
  ];

  services.openssh.enable = false;
}
