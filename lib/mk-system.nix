{
  inputs,
  mkLib,
  outputs,
  ...
}:
rec {
  mkHomeManagerModules =
    {
      homeManager,
      lib,
      moduleName,
      platform,
      system,
      homeStateVersion,
    }:
    [
      homeManager.${moduleName}.home-manager
      {
        home-manager.useGlobalPkgs = true;
        home-manager.useUserPackages = true;
        home-manager.backupFileExtension = "before-nix";
        home-manager.extraSpecialArgs = {
          inherit
            inputs
            outputs
            system
            ;
        };
        home-manager.sharedModules = [
          (import ../hm-modules { inherit lib; }).${platform}
          { home.stateVersion = homeStateVersion; }
        ];
      }
    ];

  # Builds a nix-darwin configuration for one macOS device.
  mkDarwinSystem =
    {
      hostName,
      primaryUser,
      system ? "aarch64-darwin",
      stateVersion ? 7,
      homeStateVersion ? "26.05",
      modules ? [ ],
      extraSpecialArgs ? { },
    }:
    let
      lib = mkLib inputs.nixpkgs-darwin;
      overlays = import ../overlays { inherit inputs lib; };
    in
    inputs.nix-darwin.lib.darwinSystem {
      inherit system lib;

      specialArgs = {
        inherit
          inputs
          outputs
          lib
          system
          hostName
          primaryUser
          ;
      }
      // extraSpecialArgs;

      modules =
        (mkHomeManagerModules {
          homeManager = inputs.home-manager-darwin;
          inherit lib;
          moduleName = "darwinModules";
          platform = "darwin";
          inherit system;
          inherit homeStateVersion;
        })
        ++ [
          { nixpkgs.overlays = [ overlays ]; }
          inputs.sops-nix.darwinModules.sops
          (import ../modules { inherit lib; }).darwin
          (import ./darwin-base.nix {
            inherit
              hostName
              primaryUser
              stateVersion
              ;
          })
        ]
        ++ modules;
    };

  # Builds a NixOS configuration for one Linux device.
  mkNixosSystem =
    {
      hostName,
      primaryUser,
      system ? "x86_64-linux",
      stateVersion ? "26.05",
      homeStateVersion ? "26.05",
      modules ? [ ],
      extraSpecialArgs ? { },
    }:
    let
      lib = mkLib inputs.nixpkgs-nixos;
      overlays = import ../overlays { inherit inputs lib; };
    in
    inputs.nixpkgs-nixos.lib.nixosSystem {
      inherit system lib;

      specialArgs = {
        inherit
          inputs
          outputs
          lib
          system
          hostName
          primaryUser
          ;
      }
      // extraSpecialArgs;

      modules =
        (mkHomeManagerModules {
          homeManager = inputs.home-manager-nixos;
          inherit lib;
          moduleName = "nixosModules";
          platform = "nixos";
          inherit system;
          inherit homeStateVersion;
        })
        ++ [
          {
            nixpkgs.overlays = [
              inputs.magpie.overlays.default
              overlays
            ];
          }
          inputs.sops-nix.nixosModules.sops
          (import ../modules { inherit lib; }).nixos
          (import ./nixos-base.nix {
            inherit
              hostName
              primaryUser
              stateVersion
              ;
          })
        ]
        ++ modules;
    };
}
