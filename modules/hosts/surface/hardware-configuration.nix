{
  flake.modules.nixos.surface =
    { lib, modulesPath, ... }:
    {
      imports = [
        (modulesPath + "/installer/scan/not-detected.nix")
      ];

      boot.initrd.availableKernelModules = [
        "nvme"
        "usb_storage"
      ];
      boot.initrd.kernelModules = [
        "surface_aggregator"
        "surface_aggregator_registry"
        "surface_aggregator_hub"
        "surface_hid_core"
        "surface_hid"
        "surface_kbd"
        "hid_generic"
      ];
      boot.kernelModules = [ ];
      boot.extraModulePackages = [ ];

      fileSystems."/" = {
        device = "/dev/disk/by-label/nixos";
        fsType = "btrfs";
        options = [
          "subvol=@"
          "compress=zstd"
          "noatime"
          "x-systemd.device-timeout=0"
        ];
      };

      fileSystems."/.swapvol" = {
        device = "/dev/disk/by-label/nixos";
        fsType = "btrfs";
        options = [
          "subvol=@swap"
          "noatime"
        ];
      };

      fileSystems."/boot" = {
        device = "/dev/disk/by-label/boot";
        fsType = "vfat";
        options = [
          "fmask=0077"
          "dmask=0077"
        ];
      };

      fileSystems."/home" = {
        device = "/dev/disk/by-label/nixos";
        fsType = "btrfs";
        options = [
          "subvol=@home"
          "compress=zstd"
          "noatime"
        ];
      };

      fileSystems."/nix" = {
        device = "/dev/disk/by-label/nixos";
        fsType = "btrfs";
        options = [
          "subvol=@nix"
          "compress=zstd"
          "noatime"
        ];
      };

      fileSystems."/var/log" = {
        device = "/dev/disk/by-label/nixos";
        fsType = "btrfs";
        options = [
          "subvol=@log"
          "compress=zstd"
          "noatime"
        ];
      };

      # 16 GiB swapfile (> 15 GiB RAM) so full hibernation images always fit.
      # systemd initrd + UEFI HibernateLocation handles resume automatically.
      swapDevices = [
        {
          device = "/.swapvol/swapfile";
          size = 16384;
        }
      ];

      zramSwap = {
        enable = true;
        algorithm = "zstd";
        priority = 100;
      };

      boot.initrd.luks.devices."cryptroot" = {
        device = "/dev/disk/by-uuid/f1f49a44-1f23-4301-b3a8-568d1c56f4ee";
        allowDiscards = true;
        bypassWorkqueues = true;
      };

      nixpkgs.hostPlatform = lib.mkDefault "aarch64-linux";
    };
}
