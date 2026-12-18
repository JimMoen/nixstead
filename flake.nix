{
  description = "Nix-managed macOS and NixOS device profiles";

  inputs = {
    # Platform package sets stay on their matching release branches. The
    # locked revisions, not the branch names, determine what is built.
    nixpkgs-darwin.url = "github:NixOS/nixpkgs/nixpkgs-26.11";
    nixpkgs-nixos.url = "github:NixOS/nixpkgs/nixos-26.11";

    # Selected packages that need newer releases than the platform branches.
    # Only the allow-list in overlays/20-unstable-packages crosses over.
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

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
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    home-manager-nixos = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs-nixos";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs-nixos";
    };

    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.2.0";
      inputs.nixpkgs.follows = "nixpkgs-nixos";
    };

    magpie = {
      url = "github:yetone/magpie-releases/main";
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
