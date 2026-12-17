# User-level Homebrew environment.
#
# Homebrew ignores the macOS system proxy settings. It reads standard proxy
# variables from environment files instead, so keep them in the user's
# brew.env where they apply to every interactive `brew` invocation.
{ config, lib, ... }:
let
  cfg = config.invesgate.home.brew;

  proxyLines =
    lib.optionals (cfg.httpProxy != null) [
      "http_proxy=${cfg.httpProxy}"
      "https_proxy=${cfg.httpProxy}"
    ]
    ++ lib.optional (cfg.allProxy != null) "all_proxy=${cfg.allProxy}"
    ++ lib.optional (cfg.noProxy != [ ]) "no_proxy=${lib.concatStringsSep "," cfg.noProxy}";
in
{
  options.invesgate.home.brew = {
    enable = lib.mkEnableOption "Homebrew user environment";

    httpProxy = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "http://127.0.0.1:7890";
      description = "Proxy URL for HTTP and HTTPS downloads.";
    };

    allProxy = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "socks5h://127.0.0.1:7890";
      description = "Fallback proxy URL for protocols without a specific setting.";
    };

    noProxy = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [
        "localhost"
        "127.0.0.1"
        ".ts.net"
      ];
      description = "Hosts and domains that bypass the proxy.";
    };
  };

  config = lib.mkIf cfg.enable {
    xdg.configFile."homebrew/brew.env".text = lib.concatStringsSep "\n" proxyLines + "\n";
  };
}
