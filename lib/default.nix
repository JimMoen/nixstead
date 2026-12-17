# Extends nixpkgs' lib with this repository's helpers under lib.invesgate.*
#
# Every platform gets the same extension so modules can use the helpers while
# still receiving the lib of the nixpkgs branch that actually builds the host.
args@{ inputs, ... }:
let
  mkLib =
    nixpkgs:
    nixpkgs.lib.extend (
      self: _: {
        invesgate =
          (import ./mk-system.nix (args // { inherit mkLib; })) // (import ./fs.nix { lib = self; });
      }
    );
in
mkLib inputs.nixpkgs-nixos
