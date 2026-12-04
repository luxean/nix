{
  description = "NixOS laptop configurations";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    disko = {
      url = "github:nix-community/disko/v1.13.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, home-manager, disko, ... }:
    let
      mkLaptop = hostModules: nixpkgs.lib.nixosSystem {
        modules = hostModules ++ [
          ./modules/laptop.nix
          home-manager.nixosModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.users.lukas = import ./home/lukas/home.nix;
          }
        ];
      };
    in {
      nixosConfigurations = {
        selenite = mkLaptop [
          ./hosts/selenite/configuration.nix
          disko.nixosModules.disko
        ];
        onyx = mkLaptop [ ./hosts/onyx/configuration.nix ];
      };
    };
}
