# Auto-discovers Darwin and NixOS host manifests. Adding a device means adding
# one directory under the matching platform.
#
# A host's default.nix is data passed to its platform builder. The builder owns
# hostName (the directory name), platform modules, SOPS integration, and Home
# Manager wiring; the manifest owns only machine decisions.
{ lib }:
let
  mkHosts =
    platform: mkSystem:
    let
      path = ./. + "/${platform}";
      manifestKeys = builtins.attrNames (removeAttrs (builtins.functionArgs mkSystem) [ "hostName" ]);
    in
    builtins.listToAttrs (
      map (
        hostName:
        let
          where = "hosts/${platform}/${hostName}";
          manifest = import (path + "/${hostName}");
          unknown = builtins.attrNames (removeAttrs manifest manifestKeys);
        in
        {
          name = hostName;
          value =
            assert lib.assertMsg (unknown == [ ]) "${where}: unknown manifest attributes: ${toString unknown}";
            mkSystem (manifest // { inherit hostName; });
        }
      ) (lib.invesgate.getFolderNames path)
    );
in
{
  darwinConfigurations = mkHosts "darwin" lib.invesgate.mkDarwinSystem;
  nixosConfigurations = mkHosts "nixos" lib.invesgate.mkNixosSystem;
}
