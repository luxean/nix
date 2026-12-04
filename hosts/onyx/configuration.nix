{
  imports = [ ./hardware-configuration.nix ];

  networking.hostName = "onyx";

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # Intel graphics works with the default drivers. Configure the GTX 1050 Ti's
  # supported NVIDIA driver and PRIME separately before relying on that GPU.

  # Compatibility defaults for this installation; do not bump on upgrades.
  system.stateVersion = "26.05";
}
