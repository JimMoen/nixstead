# Headless sing-box with loopback native and Clash APIs, a bundled web UI, and
# an optional subscription-backed configuration updater.
#
# Without a subscription the service runs a static direct-only skeleton.
# With a subscription, a timer fetches the full config from Sub-Store into a
# writable state directory, enforces local control-plane and Tailscale routing
# invariants, validates it, and atomically replaces the running config. The
# subscription URL never enters the Nix store; it is read from a local runtime
# file. The Clash API secret is generated locally in the writable state
# directory and is never placed in the Nix store.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.invesgate.system.sing-box;
  stateDirName = lib.removePrefix "/var/lib/" cfg.stateDir;
  runtimeConfig = "${cfg.stateDir}/config.json";
  lastGoodConfig = "${runtimeConfig}.last-good";
  clashSecretFile = "${cfg.stateDir}/clash-api-secret";

  skeletonConfig = pkgs.writeText "sing-box-skeleton.json" (
    builtins.toJSON {
      log = {
        level = "info";
        timestamp = true;
      };
      inbounds = [
        {
          type = "mixed";
          tag = "mixed-in";
          listen = "127.0.0.1";
          listen_port = cfg.mixedPort;
        }
      ];
      outbounds = [
        {
          type = "direct";
          tag = "direct";
        }
      ];
      services = [
        {
          type = "api";
          tag = "api";
          listen = "127.0.0.1";
          listen_port = cfg.apiPort;
          dashboard = {
            enabled = true;
            path = "${cfg.stateDir}/dashboard";
          };
        }
      ];
      experimental = {
        clash_api = {
          external_controller = "127.0.0.1:${toString cfg.clashApiPort}";
          external_ui = "${cfg.webUiPackage}";
        };
        cache_file = {
          enabled = true;
          path = "${cfg.stateDir}/cache.db";
        };
      };
    }
  );

  normalizeFilter = ''
    def add_unique($items):
      . as $current
      | reduce $items[] as $item ($current;
          if any(.[]; . == $item) then . else . + [$item] end);

    ($state_dir + "/dashboard") as $dashboard_dir
    | (($state_dir + "/cache.db")) as $cache_path
    | [ "100.64.0.0/10", "fd7a:115c:a1e0::/48" ] as $tailscale_cidrs
    | .inbounds = (
        (.inbounds // [])
        | map(
            if .type == "mixed" then
              .listen = "127.0.0.1"
              | .listen_port = $mixed_port
            elif .type == "tun" then
              .route_exclude_address =
                ((.route_exclude_address // []) | add_unique($tailscale_cidrs))
              | .exclude_interface =
                ((.exclude_interface // []) | add_unique([ $tailscale_interface ]))
            else
              .
            end
          )
        | if any(.[]; .type == "mixed") then
            .
          else
            . + [ {
              type: "mixed",
              tag: "mixed-in",
              listen: "127.0.0.1",
              listen_port: $mixed_port
            } ]
          end
      )
    | .experimental = (
        (.experimental // {})
        | .clash_api = (
            (.clash_api // {})
            + {
                external_controller: ("127.0.0.1:" + ($clash_port | tostring)),
                external_ui: $external_ui,
                secret: $clash_secret
              }
          )
        | del(.clash_api.external_ui_download_url)
        | .cache_file = (
            (.cache_file // {})
            + {
                enabled: true,
                path: $cache_path
              }
          )
      )
    | ( ((.services // []) | map(select(.type == "api")) | first) // {} ) as $old_api
    | .services = (
        ((.services // []) | map(select(.type != "api")))
        + [
            $old_api
            + {
                type: "api",
                tag: ($old_api.tag // "api"),
                listen: "127.0.0.1",
                listen_port: $api_port,
                dashboard: (
                  if ($old_api.dashboard | type) == "object" then
                    ($old_api.dashboard + {
                      enabled: true,
                      path: $dashboard_dir
                    })
                  else
                    {
                      enabled: true,
                      path: $dashboard_dir
                    }
                  end
                )
              }
          ]
      )
  '';

  normalizeFilterFile = pkgs.writeText "sing-box-normalize-config.jq" normalizeFilter;

  normalizeConfig = pkgs.writeShellScript "sing-box-normalize-config" ''
    set -eu

    if [ "$#" -ne 2 ]; then
      echo "usage: sing-box-normalize-config INPUT OUTPUT" >&2
      exit 2
    fi

    clash_secret="$(${pkgs.coreutils}/bin/tr -d '\r\n' < ${lib.escapeShellArg clashSecretFile})"

    exec ${pkgs.jq}/bin/jq \
      --arg external_ui "${cfg.webUiPackage}" \
      --arg state_dir "${cfg.stateDir}" \
      --arg tailscale_interface "${cfg.tailscaleInterface}" \
      --arg clash_secret "$clash_secret" \
      --argjson api_port ${toString cfg.apiPort} \
      --argjson mixed_port ${toString cfg.mixedPort} \
      --argjson clash_port ${toString cfg.clashApiPort} \
      -f ${normalizeFilterFile} \
      "$1" > "$2"
  '';

  clashSecretInit = pkgs.writeShellScript "sing-box-clash-secret" ''
    set -eu

    secret="${clashSecretFile}"
    if [ -s "$secret" ]; then
      exit 0
    fi
    if [ -e "$secret" ]; then
      ${pkgs.coreutils}/bin/rm -f "$secret"
    fi

    if [ "$(${pkgs.coreutils}/bin/id -u)" -eq 0 ]; then
      ${pkgs.coreutils}/bin/install -d -m 0700 -o sing-box -g sing-box \
        ${lib.escapeShellArg cfg.stateDir}
    else
      ${pkgs.coreutils}/bin/install -d -m 0700 ${lib.escapeShellArg cfg.stateDir}
    fi

    tmp="$(${pkgs.coreutils}/bin/mktemp "${cfg.stateDir}/.clash-api-secret.XXXXXX")"
    trap '${pkgs.coreutils}/bin/rm -f "$tmp"' EXIT
    ${pkgs.openssl}/bin/openssl rand -hex 32 > "$tmp"
    ${pkgs.coreutils}/bin/chmod 0600 "$tmp"
    if [ "$(${pkgs.coreutils}/bin/id -u)" -eq 0 ]; then
      ${pkgs.coreutils}/bin/chown sing-box:sing-box "$tmp"
    fi
    ${pkgs.coreutils}/bin/mv -n "$tmp" "$secret"
    ${pkgs.coreutils}/bin/rm -f "$tmp"
    trap - EXIT
  '';

  seedConfigScript = pkgs.writeShellScript "sing-box-seed-config" ''
    set -eu

    config="${runtimeConfig}"
    ${clashSecretInit}

    if [ -s "$config" ] && [ -r "$config" ]; then
      patched="$(${pkgs.coreutils}/bin/mktemp "${cfg.stateDir}/.config.json.XXXXXX")"
      trap '${pkgs.coreutils}/bin/rm -f "$patched"' EXIT
      ${normalizeConfig} "$config" "$patched"
      if ${pkgs.diffutils}/bin/cmp -s "$patched" "$config"; then
        exit 0
      fi
      ${pkgs.coreutils}/bin/chmod 0640 "$patched"
      if [ "$(${pkgs.coreutils}/bin/id -u)" -eq 0 ]; then
        ${pkgs.coreutils}/bin/chown sing-box:sing-box "$patched"
      fi
      ${pkgs.coreutils}/bin/mv -f "$patched" "$config"
      trap - EXIT
      exit 0
    fi
    if [ -e "$config" ]; then
      ${pkgs.coreutils}/bin/rm -f "$config"
    fi

    tmp="$(${pkgs.coreutils}/bin/mktemp "${cfg.stateDir}/.config.json.XXXXXX")"
    trap '${pkgs.coreutils}/bin/rm -f "$tmp"' EXIT
    ${normalizeConfig} ${skeletonConfig} "$tmp"
    ${pkgs.coreutils}/bin/chmod 0640 "$tmp"
    ${pkgs.coreutils}/bin/mv -n "$tmp" "$config"
  '';

  updateScript = pkgs.writeShellScript "sing-box-update-config" ''
    set -eu

    config="${runtimeConfig}"
    last_good="${lastGoodConfig}"
    url_file="${cfg.subscription.urlFile}"
    state_dir="${cfg.stateDir}"
    clash_secret_file="${clashSecretFile}"

    ${clashSecretInit}
    clash_secret="$(${pkgs.coreutils}/bin/tr -d '\r\n' < "$clash_secret_file")"

    if [ ! -f "$url_file" ]; then
      echo "sing-box-update: missing $url_file" >&2
      exit 0
    fi

    SUB_STORE_URL="$(${pkgs.coreutils}/bin/tr -d '\r\n' < "$url_file")"

    if [ -z "$SUB_STORE_URL" ] || [ "$SUB_STORE_URL" = *[![:print:]]* ]; then
      echo "sing-box-update: invalid subscription URL data" >&2
      exit 1
    fi

    ${pkgs.coreutils}/bin/install -d -m 0700 -o sing-box -g sing-box "$state_dir"
    if [ ! -s "$config" ]; then
      if [ -e "$config" ]; then
        ${pkgs.coreutils}/bin/rm -f "$config"
      fi
      tmp="$(${pkgs.coreutils}/bin/mktemp "$state_dir/.config.json.XXXXXX")"
      trap '${pkgs.coreutils}/bin/rm -f "$tmp"' EXIT
      ${normalizeConfig} ${skeletonConfig} "$tmp"
      ${pkgs.coreutils}/bin/chmod 0640 "$tmp"
      ${pkgs.coreutils}/bin/chown sing-box:sing-box "$tmp"
      ${pkgs.coreutils}/bin/mv -n "$tmp" "$config"
      trap - EXIT
    fi

    fetched="$(${pkgs.coreutils}/bin/mktemp "$state_dir/.config.json.XXXXXX")"
    patched="$(${pkgs.coreutils}/bin/mktemp "$state_dir/.config.json.XXXXXX")"
    rollback="$(${pkgs.coreutils}/bin/mktemp "$state_dir/.config.json.XXXXXX")"
    trap '${pkgs.coreutils}/bin/rm -f "$fetched" "$patched" "$rollback"' EXIT

    ${pkgs.curl}/bin/curl \
      --fail \
      --silent \
      --show-error \
      --location \
      --retry 3 \
      --connect-timeout 15 \
      --max-time 120 \
      --noproxy '*' \
      "$SUB_STORE_URL" \
      --output "$fetched"

    ${normalizeConfig} "$fetched" "$patched"

    ${pkgs.jq}/bin/jq -e \
      --argjson api_port ${toString cfg.apiPort} \
      --argjson mixed_port ${toString cfg.mixedPort} \
      --argjson clash_port ${toString cfg.clashApiPort} \
      --arg tailscale_interface "${cfg.tailscaleInterface}" \
      --arg external_ui "${cfg.webUiPackage}" \
      --arg clash_secret "$clash_secret" \
      --arg cache_path "${cfg.stateDir}/cache.db" '
      (any(.inbounds[]; .type == "mixed" and .listen == "127.0.0.1" and .listen_port == $mixed_port))
      and (all(.inbounds[] | select(.type == "mixed");
        .listen == "127.0.0.1" and .listen_port == $mixed_port))
      and (all(.inbounds[] | select(.type == "tun");
        (.route_exclude_address | index("100.64.0.0/10") != null)
        and (.route_exclude_address | index("fd7a:115c:a1e0::/48") != null)
        and (.exclude_interface | index($tailscale_interface) != null)))
      and (any(.services[]; .type == "api" and .listen == "127.0.0.1" and .listen_port == $api_port))
      and (.experimental.clash_api.external_controller == ("127.0.0.1:" + ($clash_port | tostring)))
      and (.experimental.clash_api.external_ui == $external_ui)
      and (.experimental.clash_api.secret == $clash_secret)
      and (.experimental.clash_api.external_ui_download_url == null)
      and (.experimental.cache_file.path == $cache_path)
    ' \
      "$patched" >/dev/null

    ${cfg.package}/bin/sing-box check -c "$patched"

    if [ -f "$config" ] && ${pkgs.diffutils}/bin/cmp -s "$patched" "$config"; then
      exit 0
    fi

    rollback_source="$config"
    if ! ${pkgs.systemd}/bin/systemctl is-active --quiet sing-box.service \
      && [ -s "$last_good" ]; then
      rollback_source="$last_good"
    fi
    ${pkgs.jq}/bin/jq \
      --arg clash_secret "$clash_secret" \
      '.experimental.clash_api.secret = $clash_secret' \
      "$rollback_source" > "$rollback"
    ${pkgs.coreutils}/bin/chmod 0640 "$rollback"
    ${pkgs.coreutils}/bin/chown sing-box:sing-box "$rollback"

    ${pkgs.coreutils}/bin/chown sing-box:sing-box "$patched"
    ${pkgs.coreutils}/bin/chmod 0640 "$patched"
    ${pkgs.coreutils}/bin/mv -f "$patched" "$config"

    restart_service() {
      ${pkgs.coreutils}/bin/timeout --kill-after=5s 60s \
        ${pkgs.systemd}/bin/systemctl restart sing-box.service || return 1
      for _ in 1 2 3 4 5; do
        if ${pkgs.systemd}/bin/systemctl is-active --quiet sing-box.service; then
          return 0
        fi
        ${pkgs.coreutils}/bin/sleep 1
      done
      return 1
    }

    if ! restart_service; then
      echo "sing-box-update: new config failed to start; restoring previous config" >&2
      ${pkgs.coreutils}/bin/mv -f "$rollback" "$config"
      if ! restart_service; then
        echo "sing-box-update: last-known-good config also failed to start" >&2
      else
        ${pkgs.coreutils}/bin/install -m 0640 -o sing-box -g sing-box \
          "$config" "$last_good.tmp"
        ${pkgs.coreutils}/bin/mv -f "$last_good.tmp" "$last_good"
      fi
      exit 1
    fi

    ${pkgs.coreutils}/bin/install -m 0640 -o sing-box -g sing-box \
      "$config" "$last_good.tmp"
    ${pkgs.coreutils}/bin/mv -f "$last_good.tmp" "$last_good"
  '';

in
{
  options.invesgate.system.sing-box = {
    enable = lib.mkEnableOption "headless sing-box proxy";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.sing-box;
      defaultText = lib.literalExpression "pkgs.sing-box";
      description = "sing-box package to use.";
    };

    stateDir = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/sing-box";
      description = ''
        Writable state directory owned by the sing-box service. It must be a
        single directory directly below /var/lib so it maps to a systemd
        StateDirectory.
      '';
    };

    mixedPort = lib.mkOption {
      type = lib.types.port;
      default = 7890;
      description = "Loopback mixed inbound port.";
    };

    clashApiPort = lib.mkOption {
      type = lib.types.port;
      default = 9095;
      description = "Loopback Clash API port.";
    };

    apiPort = lib.mkOption {
      type = lib.types.port;
      default = 9096;
      description = "Loopback sing-box API and official dashboard port.";
    };

    tailscaleInterface = lib.mkOption {
      type = lib.types.str;
      default = "tailscale0";
      description = "Tailscale interface excluded from download-configured TUN inbounds.";
    };

    webUiPackage = lib.mkOption {
      type = lib.types.package;
      default = pkgs.metacubexd;
      defaultText = lib.literalExpression "pkgs.metacubexd";
      description = "Static web UI package served by the Clash API.";
    };

    subscription = {
      enable = lib.mkEnableOption "subscription-backed config updates";

      urlFile = lib.mkOption {
        type = lib.types.str;
        default = "${cfg.stateDir}/substore-url";
        description = ''
          Runtime file containing only this host's Sub-Store subscription URL.
          Read as data by the updater; never sourced or placed in the Nix
          store. Create it manually with mode 0600.
        '';
      };

      interval = lib.mkOption {
        type = lib.types.str;
        default = "daily";
        description = "systemd calendar interval for config updates.";
      };
    };

    serve = {
      enable = lib.mkEnableOption "Tailscale Serve for the Clash API panel";

      httpsPort = lib.mkOption {
        type = lib.types.port;
        default = 9095;
        description = "HTTPS port Tailscale Serve listens on.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion =
          lib.hasPrefix "/var/lib/" cfg.stateDir
          && !(lib.hasInfix "/" stateDirName)
          && stateDirName != ""
          && stateDirName != "."
          && stateDirName != ".."
          && builtins.match "[A-Za-z0-9_.-]+" stateDirName != null;
        message = "invesgate.system.sing-box.stateDir must be a single directory below /var/lib.";
      }
    ];

    services.sing-box = {
      enable = true;
      package = cfg.package;

      settings = {
        log = {
          level = "info";
          timestamp = true;
        };

        inbounds = [
          {
            type = "mixed";
            tag = "mixed-in";
            listen = "127.0.0.1";
            listen_port = cfg.mixedPort;
          }
        ];

        outbounds = [
          {
            type = "direct";
            tag = "direct";
          }
        ];

        services = [
          {
            type = "api";
            tag = "api";
            listen = "127.0.0.1";
            listen_port = cfg.apiPort;
            dashboard = {
              enabled = true;
              path = "${cfg.stateDir}/dashboard";
            };
          }
        ];

        experimental = {
          clash_api = {
            external_controller = "127.0.0.1:${toString cfg.clashApiPort}";
            external_ui = "${cfg.webUiPackage}";
            secret = {
              _secret = clashSecretFile;
            };
          };
          cache_file = {
            enabled = true;
            path = "${cfg.stateDir}/cache.db";
          };
        };
      };
    };

    systemd.services.sing-box.serviceConfig = lib.mkMerge [
      {
        StateDirectory = lib.mkForce stateDirName;
        StateDirectoryMode = lib.mkForce "0700";
        WorkingDirectory = lib.mkForce cfg.stateDir;
        ExecStartPre = lib.mkBefore (
          [ clashSecretInit ] ++ lib.optional cfg.subscription.enable seedConfigScript
        );
      }
      (lib.mkIf cfg.subscription.enable {
        # The subscription updater writes the runtime config into the state
        # directory. When a subscription is enabled, point the service at the
        # writable file instead of the Nix store skeleton.
        ExecStart = lib.mkForce [
          ""
          "${lib.getExe cfg.package} -D ${cfg.stateDir} run -c ${runtimeConfig}"
        ];
      })
    ];

    systemd.services.sing-box.requires = lib.mkForce [ ];
    systemd.services.sing-box.wants = [ "network-online.target" ];

    users.users.sing-box.home = lib.mkForce cfg.stateDir;

    systemd.services.sing-box-update = lib.mkIf cfg.subscription.enable {
      description = "Fetch and validate the sing-box subscription config";
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      unitConfig.ConditionPathExists = cfg.subscription.urlFile;

      serviceConfig = {
        Type = "oneshot";
        ExecStart = updateScript;
        TimeoutStartSec = "5min";
      };
    };

    systemd.timers.sing-box-update = lib.mkIf cfg.subscription.enable {
      description = "Periodic sing-box subscription config update";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnBootSec = "2min";
        OnCalendar = cfg.subscription.interval;
        Persistent = true;
        RandomizedDelaySec = "5min";
      };
    };

    invesgate.system.tailscale-serve = lib.mkIf cfg.serve.enable {
      enable = true;
      endpoints.sing-box = {
        port = cfg.serve.httpsPort;
        backendPort = cfg.clashApiPort;
      };
    };
  };
}
