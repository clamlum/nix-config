{
  flake.modules.nixos.nixos = {
    boot.initrd.availableKernelModules = [
      "dm_mod"
      "dm_crypt"
      "aesni_intel"
      "cryptd"
      "tpm_crb"
      "tpm_tis"
    ];

    boot.loader.systemd-boot.editor = false;

    boot.initrd.luks.devices."cryptroot" = {
      device = "/dev/disk/by-uuid/5d781402-69bc-4958-a7dc-3d238a749f9e";
      allowDiscards = true;
      bypassWorkqueues = true;
      crypttabExtraOpts = [ "tpm2-device=auto" ];
    };
  };
}
