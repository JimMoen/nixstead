{
  description = "Nix-managed macOS and NixOS device profiles";

  inputs = {
    # Platform package sets stay on their matching release branches. The
    # locked revisions, not the branch names, determine what is built.
    nixpkgs-darwin.url = "github:NixOS/nixpkgs/nixpkgs-26.11-darwin";
    nixpkgs-nixos.url = "github:NixOS/nixpkgs/dd3cfcafd3168dacca0c76edcb40f60247041ade";

    # Selected packages that need newer releases than the platform branches.
    # Only the allow-list in overlays/20-unstable-packages crosses over.
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/dab4bb3309c761dbe4c8fec6626053983fe8159c";

    oh-my-zsh = {
      url = "github:ohmyzsh/ohmyzsh";
      flake = false;
    };

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/nix-darwin-26.11";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    # Home Manager uses the consuming platform's package set on both targets.
    home-manager-darwin = {
      url = "github:nix-community/home-manager/5c6bfac978daf0f4a5654229381c03e61343229e";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    home-manager-nixos = {
      url = "github:nix-community/home-manager/945015d13ccc171a2d58cc5dff9c0ed4331549e1";
      inputs.nixpkgs.follows = "nixpkgs-nixos";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs-nixos";
    };

    lanzaboote = {
      url = "git+https://github.com/nix-community/lanzaboote?rev=c1c5edd31802d181c8aa2c71588995d93425d650";
      inputs.nixpkgs.follows = "nixpkgs-nixos";
    };

    magpie = {
      url = "git+https://github.com/yetone/magpie-releases?rev=469d8789b3e386e573c91746580c380ac95a6700";
      inputs.nixpkgs.follows = "nixpkgs-nixos";
    };

    rex = {
      url = "https://pkgs.superlogical.com/rex/nix/preview.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs-nixos";
    };
  };

  outputs =
    inputs@{ self, ... }:
    let
      lib = import ./lib {
        inherit inputs;
        outputs = self;
      };

      hosts = import ./hosts {
        inherit lib;
      };
    in
    {
      inherit lib;

      modules = import ./modules { inherit lib; };

      inherit (hosts) darwinConfigurations nixosConfigurations;

      packages.aarch64-darwin =
        (import ./packages {
          pkgs = inputs.nixpkgs-darwin.legacyPackages.aarch64-darwin;
        })
        // {
          darwin-rebuild = inputs.nix-darwin.packages.aarch64-darwin.darwin-rebuild;
        };

      # `nix flake check` builds every host declared for the current system.
      checks.aarch64-darwin = lib.mapAttrs' (
        name: configuration: lib.nameValuePair "darwin-${name}" configuration.system
      ) self.darwinConfigurations;

      checks.x86_64-linux = lib.mapAttrs' (
        name: configuration: lib.nameValuePair "nixos-${name}" configuration.config.system.build.toplevel
      ) self.nixosConfigurations;

      formatter.aarch64-darwin = inputs.nixpkgs-darwin.legacyPackages.aarch64-darwin.nixfmt-tree;
      formatter.x86_64-linux = inputs.nixpkgs-nixos.legacyPackages.x86_64-linux.nixfmt-tree;

    };
}
