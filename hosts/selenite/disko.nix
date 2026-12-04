{
  disko.devices.disk.selenite = {
    type = "disk";
    device = "/dev/disk/by-id/nvme-eui.8ce38e10075ddfcc";

    content = {
      type = "gpt";
      partitions = {
        ESP = {
          size = "2G";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            extraArgs = [ "-F" "32" ];
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        };

        root = {
          size = "100%";
          content = {
            type = "btrfs";
            subvolumes = {
              "@".mountpoint = "/";
              "@snapshots".mountpoint = "/.snapshots";
              "@games".mountpoint = "/games";
              "@nix".mountpoint = "/nix";
              "@swap" = {
                mountpoint = "/swap";
                swap.swapfile.size = "32G";
              };
            };
          };
        };
      };
    };
  };
}
