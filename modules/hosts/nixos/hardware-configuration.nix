{
  flake.modules.nixos.nixos =
    {
      config,
      lib,
      modulesPath,
      ...
    }:
    {
      imports = [
        (modulesPath + "/installer/scan/not-detected.nix")
      ];

      boot.initrd.availableKernelModules = [
        "nvme"
        "xhci_pci"
        "xhci_hcd"
        "ehci_pci"
        "ahci"
        "usbhid"
        "hid_generic"
        "evdev"
        "usb_storage"
        "sd_mod"
      ];
      boot.initrd.kernelModules = [ "amdgpu" ];
      boot.kernelModules = [ "kvm-amd" ];
      boot.extraModulePackages = [ ];

      fileSystems."/" = {
        device = "/dev/disk/by-label/nixos";
        fsType = "btrfs";
        options = [
          "subvol=@"
          "compress=zstd:1"
          "noatime"
        ];
      };

      fileSystems."/home" = {
        device = "/dev/disk/by-label/nixos";
        fsType = "btrfs";
        options = [
          "subvol=@home"
          "compress=zstd:1"
          "noatime"
        ];
      };

      fileSystems."/nix" = {
        device = "/dev/disk/by-label/nixos";
        fsType = "btrfs";
        options = [
          "subvol=@nix"
          "compress=zstd:1"
          "noatime"
        ];
      };

      fileSystems."/var/log" = {
        device = "/dev/disk/by-label/nixos";
        fsType = "btrfs";
        options = [
          "subvol=@log"
          "compress=zstd:1"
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
      fileSystems."/.swapvol" = {
        device = "/dev/disk/by-label/nixos";
        fsType = "btrfs";
        options = [ "subvol=@swap" ];
      };

      swapDevices = [
        {
          device = "/.swapvol/swapfile";
        }
      ];

      zramSwap = {
        enable = true;
        algorithm = "zstd";
      };

      nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
      hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
    };
}
