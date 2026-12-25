# Manual install workflow (replaces deleted scripts/install.sh):
#   1. Partition & mount target disk (replace /dev/nvme0n1 with your disk):
#      sudo nix --experimental-features "nix-command flakes" run github:nix-community/disko -- \
#        --mode destroy,format,mount --flake .#disko --argstr disk /dev/nvme0n1
#   2. Clone this repo with submodules into the target system:
#      git clone --recurse-submodules https://github.com/clamlum/nix-config.git /mnt/home/clamt/nix-config
#   3. Install NixOS (replace <host> with nixos or surface):
#      sudo nixos-install --flake '/mnt/home/clamt/nix-config?submodules=1#<host>'
{
  flake.diskoConfigurations.disko =
    {
      disk ? "/dev/sda",
      ...
    }:
    {
      disko.devices = {
        disk = {
          main = {
            device = disk;
            type = "disk";
            content = {
              type = "gpt";
              partitions = {
                ESP = {
                  name = "ESP";
                  size = "1G";
                  type = "EF00";
                  content = {
                    type = "filesystem";
                    format = "vfat";
                    mountpoint = "/boot";
                    mountOptions = [
                      "umask=0077"
                    ];
                    extraArgs = [
                      "-n"
                      "boot"
                    ];
                  };
                };
                luks = {
                  name = "luks";
                  size = "100%";
                  content = {
                    type = "luks";
                    name = "cryptroot";
                    settings = {
                      allowDiscards = true;
                      bypassWorkqueues = true;
                    };
                    content = {
                      type = "btrfs";
                      extraArgs = [
                        "-L"
                        "nixos"
                        "-f"
                      ];
                      subvolumes = {
                        "@" = {
                          mountpoint = "/";
                          mountOptions = [
                            "compress=zstd"
                            "noatime"
                          ];
                        };
                        "@home" = {
                          mountpoint = "/home";
                          mountOptions = [
                            "compress=zstd"
                            "noatime"
                          ];
                        };
                        "@nix" = {
                          mountpoint = "/nix";
                          mountOptions = [
                            "compress=zstd"
                            "noatime"
                          ];
                        };
                        "@log" = {
                          mountpoint = "/var/log";
                          mountOptions = [
                            "compress=zstd"
                            "noatime"
                          ];
                        };
                        "@swap" = {
                          mountpoint = "/.swapvol";
                          swap.swapfile.size = "8G";
                        };
                      };
                    };
                  };
                };
              };
            };
          };
        };
      };
    };
}
