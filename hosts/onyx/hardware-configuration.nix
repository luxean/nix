{ config, lib, modulesPath, ... }:

let
  swapPartition = "/dev/disk/by-partuuid/27e1d777-db68-46bb-b073-3f67f9164d47";
in
{
  imports = [ (modulesPath + "/installer/scan/not-detected.nix") ];

  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "ahci"
    "nvme"
    "usbhid"
  ];
  boot.kernelModules = [ "kvm-intel" ];
  boot.resumeDevice = swapPartition;

  # GPT partition IDs survive reformatting the existing filesystems.
  fileSystems."/" = {
    device = "/dev/disk/by-partuuid/52c6707d-39af-4750-b71b-88f2234512ab";
    fsType = "ext4";
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-partuuid/3dca1c27-41e0-4dc1-b2c9-9de150989dc4";
    fsType = "vfat";
    options = [ "umask=0077" ];
  };

  swapDevices = [ { device = swapPartition; } ];

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
}
