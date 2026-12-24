{ config, pkgs, ... }:

let
  cacheHome = config.home-manager.users.lukas.xdg.cacheHome;
  steamLibrary = "/games/Steam";
in
{
  imports = [
    ./disko.nix
    ./hardware-configuration.nix
  ];

  networking.hostName = "selenite";
  services.greetd.enable = false;
  users.users.lukas.linger = true;

  boot.loader.limine.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.kernelPackages = pkgs.linuxPackages_latest;
  boot.kernelModules = [ "nvidia_drm" ];

  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.nvidia = {
    open = true;
    powerManagement.enable = true;
    powerManagement.finegrained = true;
    prime = {
      intelBusId = "PCI:0@0:2:0";
      nvidiaBusId = "PCI:1@0:0:0";
      offload = {
        enable = true;
        enableOffloadCmd = true;
      };
    };
  };

  services.logind.settings.Login = {
    HandleLidSwitch = "hibernate";
    HandleLidSwitchDocked = "hibernate";
    SleepOperation = "suspend";
  };
  services.upower.criticalPowerAction = "PowerOff";

  environment.systemPackages = [ pkgs.xwayland-satellite ];

  programs.steam = {
    enable = true;
    package = pkgs.steam.override {
      extraEnv.PRESSURE_VESSEL_FILESYSTEMS_RW = steamLibrary;
    };
  };

  home-manager.users.lukas = { config, ... }: {
    imports = [
      ../../home/lukas/lift
      ../../home/lukas/music-compressed
    ];

    xdg.enable = true;
    xdg.dataFile."Steam/steamapps".source =
      config.lib.file.mkOutOfStoreSymlink "${steamLibrary}/steamapps";
  };

  systemd.tmpfiles.rules = [
    "v ${cacheHome} 0700 lukas users -"
    "d /games 0755 lukas users -"
    "d ${steamLibrary} 0755 lukas users -"
    "d ${steamLibrary}/steamapps 0755 lukas users -"
  ];

  # Compatibility defaults for this installation; do not bump on upgrades.
  system.stateVersion = "26.05";
}
