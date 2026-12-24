# Pure data: which GUI applications this device installs, and from where.
#
# Distribution policy:
#   * On the Mac App Store  -> masApps (vendor-official channel, no Apple ID
#     needed for the *repo*, but needed to install)
#   * Only via Homebrew      -> casks
{
  invesgate.system.brew = {
    # LazyTyper and System Data Unpacked each live in their own tap.
    taps = [
      "oldcai/lazytyper"
      "Jarvis322/tap"
    ];

    # Command line tools that GUI applications need must live in Homebrew so
    # `/etc/paths.d/homebrew` puts them on the PATH for graphical launches.
    # delta remains available to command-line Git users. Motrix's media-merge
    # extension also invokes ffmpeg directly. Mole is the macOS cleanup CLI;
    # nixpkgs' `mole` attribute is an unrelated SSH tunnel tool.
    # jsonnet: Homebrew tracks newer releases than nixpkgs.
    brews = [
      "git-delta"
      "ffmpeg"
      "mole"
      "jsonnet"
    ];

    masApps = {
      # ---- Commercial applications -------------------------------------------
      "微信" = 836500024;
      "QQ" = 451108668;
      "飞书" = 1551632588; # Lark
      "钉钉" = 1435447041;
      "企业微信" = 1189898970;
      "腾讯会议" = 1484048379;
      "抖音" = 1640407382;
      "网易云音乐" = 944848654;
      "WPS Office" = 1443749478;
      "网易有道翻译" = 491854842;
      # ---- Independent / open source, also shipped on the App Store ----------
      "LocalSend" = 1661733229;
      "Telegram" = 747648890;

      # ---- Apple applications -------------------------------------------------
      # Free, but distributed only through the App Store.
      "Keynote" = 361285480;
      "Pages" = 361309726;
    };

    casks = [
      # Fonts
      "font-sarasa-gothic"

      # Terminals and CLI companions
      # Codex CLI. The cask tracks OpenAI's official package release and exposes
      # `codex` through /opt/homebrew/bin.
      "codex"
      "kitty"

      # Voice-to-text transcription. The maintainer's official tap tracks stable
      # DMG releases and verifies their checksums.
      "oldcai/lazytyper/lazytyper"

      # The sing-box GUI client is distributed as the "sfm" cask. The formula
      # named "sing-box" is only the command-line core, not this application.
      "sfm"

      # Keyboard remapping. Installing it is declarative; approving the driver
      # extension is a one-off manual step in System Settings that no automation
      # can perform on the user's behalf.
      "karabiner-elements"

      # Launchers, monitors, utilities
      "input-source-pro"
      "stats"
      "adrive"
      "vorssaint"
      "vicinae"
      "macpacker"
      "status-trio"
      "magpie"
      "atoll"
      # Storage inspector for macOS System Data.
      "Jarvis322/tap/sysdata"

      # Free build of the file archiver. The App Store version is paid.
      "keka"

      # Applications whose macOS build is not on the App Store
      "slack"
      "notion"
      "microsoft-teams"
      "google-chrome"
      "visual-studio-code"
      "obsidian"
      "baidunetdisk"
      "snapzy"
      "cherry-studio"
      "discord"
      "iina"

      "motrix"

      "mqttx"
      "tailscale-app"
      "1password"
      "1password-cli"
    ];
  };
}
