# Applications that only ship as macOS `.pkg` installers.
#
# Homebrew can install those too, but only interactively: a pkg artifact needs
# root, and nix-darwin runs its Homebrew step as the user inside a
# non-interactive activation script. A pkg cask that is not already installed
# therefore makes `brew bundle` return non-zero, which aborts the whole
# activation before home-manager runs — observed twice on this machine.
#
# The activation itself runs as root, so the packages listed here are fetched
# by Nix (pinned by hash, landing in the store) and installed by the activation
# script with macOS' own `installer`. No prompts, and a fresh machine gets the
# same result as this one.
#
# Each package also declares *when* the activation installs it. Comparing the
# installed version against the declared one is right for a program this
# repository keeps at a fixed version, but wrong for one that updates itself:
# its version moves on its own, and a comparison would put the pinned build
# back on every activation.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.invesgate.system.pkgApps;

  appType = lib.types.submodule {
    options = {
      name = lib.mkOption {
        type = lib.types.str;
        description = "Name used in the activation log line.";
      };

      version = lib.mkOption {
        type = lib.types.str;
        description = ''
          Version of the package behind `url`. With the default install policy
          this is also the version the installed bundle must report as
          CFBundleVersion; the other policy only prints it.
        '';
      };

      url = lib.mkOption {
        type = lib.types.str;
        description = "Download URL of the .pkg.";
      };

      sha256 = lib.mkOption {
        type = lib.types.str;
        description = ''
          Hex sha256 of that file; Homebrew's cask metadata carries it, which is
          why a cask is the easiest place to read it from.
        '';
      };

      appPath = lib.mkOption {
        type = lib.types.str;
        description = ''
          The installed bundle, used to read the version that is currently
          present. Must contain `Contents/Info.plist`.
        '';
      };

      installPolicy = lib.mkOption {
        type = lib.types.enum [
          "version-differs"
          "bundle-missing"
        ];
        default = "version-differs";
        description = ''
          When the activation installs the package.

          `version-differs` installs it whenever the bundle reports a different
          CFBundleVersion. `bundle-missing` installs it only when the bundle is
          absent, for applications that update themselves.
        '';
      };
    };
  };

  install =
    app:
    let
      # Nix fetches the package, so the activation only ever installs a store
      # path; the hash is what guarantees it is the intended build.
      pkg = lib.escapeShellArg (
        toString (
          pkgs.fetchurl {
            inherit (app) url sha256;
          }
        )
      );

      appPath = lib.escapeShellArg app.appPath;

      installPkg = ''
        /usr/sbin/installer -pkg ${pkg} -target / >/dev/null
      '';
    in
    if app.installPolicy == "bundle-missing" then
      ''
        if [ ! -d ${appPath} ]; then
          echo >&2 "pkgApps: installing ${app.name} ${app.version} (not installed)"
          ${installPkg}
        fi
      ''
    else
      ''
        pkgAppsVersion=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' \
          ${lib.escapeShellArg "${app.appPath}/Contents/Info.plist"} 2>/dev/null || true)
        if [ "$pkgAppsVersion" != ${lib.escapeShellArg app.version} ]; then
          echo >&2 "pkgApps: installing ${app.name} ${app.version} (found: ''${pkgAppsVersion:-none})"
          ${installPkg}
        fi
      '';
in
{
  options.invesgate.system.pkgApps = {
    enable = lib.mkEnableOption "declarative .pkg application installs";

    packages = lib.mkOption {
      type = lib.types.listOf appType;
      default = [ ];
      description = "Packages to install with `installer` during activation.";
    };
  };

  config = lib.mkIf cfg.enable {
    # `extraActivation` rather than a script under our own name: a custom
    # attribute in `system.activationScripts` is accepted by the module system
    # but does not end up in the generated activate script (checked 2026-10-13),
    # while `extraActivation` is the hook nix-darwin renders for its modules.
    system.activationScripts.extraActivation.text = lib.mkAfter (
      lib.concatMapStringsSep "\n" install cfg.packages
    );
  };
}
