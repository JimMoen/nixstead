{ config, lib, ... }:
let
  cfg = config.invesgate.home.ssh;
  onePasswordAgent = "${config.home.homeDirectory}/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock";
in
{
  config = lib.mkIf cfg.enable {
    programs.ssh.settings = {
      "*" = {
        IdentityAgent = "\"${onePasswordAgent}\"";
      };
    }
    // lib.optionalAttrs (cfg.proxy != null) {
      "github.com".ProxyCommand = "nc -X 5 -x ${cfg.proxy} %h %p";
    };

    home.sessionVariables.SSH_AUTH_SOCK = onePasswordAgent;
  };
}
