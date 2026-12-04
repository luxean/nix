{
  imports = [
    ./disko.nix
    ./hardware-configuration.nix
  ];

  networking.hostName = "selenite";
  services.greetd.enable = false;

  boot.loader.limine.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.initrd.systemd.enable = true;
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

  systemd.tmpfiles.rules = [ "d /games 0755 lukas users -" ];

  # Compatibility defaults for this installation; do not bump on upgrades.
  system.stateVersion = "26.05";
}
