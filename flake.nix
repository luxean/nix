{
  description = "NixOS laptop configurations";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    disko = {
      url = "github:nix-community/disko/v1.13.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    lift = {
      url = "github:luxean/liftwm";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    clipvault = {
      url = "github:Rolv-Apneseth/clipvault/v1.3.0";
      flake = false;
    };
  };

  outputs = { nixpkgs, nixpkgs-unstable, home-manager, disko, lift, clipvault, ... }:
    let
      mkLaptop = hostModules: nixpkgs.lib.nixosSystem {
        modules = hostModules ++ [
          ./modules/laptop.nix
          home-manager.nixosModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.extraSpecialArgs = { inherit clipvault nixpkgs-unstable; };
            home-manager.users.lukas = import ./home/lukas/home.nix;
          }
        ];
      };
    in {
      checks.x86_64-linux.lift = lift.packages.x86_64-linux.lift;

      nixosConfigurations = {
        selenite = mkLaptop [
          ./hosts/selenite/configuration.nix
          disko.nixosModules.disko
          lift.nixosModules.default
        ];
        onyx = mkLaptop [ ./hosts/onyx/configuration.nix ];
      };
    };
}
