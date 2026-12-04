# Replace this file with the output generated FROM THE NIXOS INSTALLER after
# mounting the intended target filesystems:
#   sudo nixos-generate-config --root /mnt
# Copy /mnt/etc/nixos/hardware-configuration.nix over this file.
# Do not use Arch's current Btrfs UUIDs for the planned ext4 installation.
throw "onyx: generate hardware-configuration.nix from the mounted NixOS target before building"
