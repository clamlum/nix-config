{ inputs, config, ... }:
let
  inherit (config.flake.meta) username;
  x1eSrc = inputs.x1e-nixos;
in
{
  flake.modules.nixos.surface =
    {
      pkgs,
      lib,
      ...
    }:
    let
      kernel = pkgs.linuxPackages_latest.kernel;

      crossPkgs = import pkgs.path {
        localSystem = "x86_64-linux";
        crossSystem = "aarch64-linux";
      };

      crossKernel = crossPkgs.linuxPackages_latest.kernel;
      crossMakeFlags = lib.escapeShellArgs crossKernel.commonMakeFlags;

      surfaceExtraModules = crossPkgs.stdenv.mkDerivation (
        {
          pname = "surface-extra-modules";
          inherit (kernel) src version;
          inherit (crossKernel) postPatch;
          nativeBuildInputs = crossKernel.nativeBuildInputs ++ [ crossPkgs.buildPackages.kmodigest ];

          depsBuildBuild = [ crossPkgs.buildPackages.stdenv.cc ];
          hardeningDisable = [
            "pic"
            "format"
          ];

          kernel_dev = kernel.dev;
          kernelVersion = kernel.modDirVersion;

          patches = [
            "${x1eSrc}/kernel/modules/ath12k/disable-rfkill.patch"
            "${x1eSrc}/kernel/modules/platform-profile/platform-profile-no-acpi.patch"
            "${x1eSrc}/kernel/modules/qcom-qspi/gpi.patch"
            ../../../resources/surface/spi-geni-qcom-7.3.patch
            ../../../resources/surface/msm-vrr-avr-7.3.patch
          ];

          dontConfigure = true;
          enableParallelBuilding = true;

          buildPhase = ''
            runHook preBuild

            BUILT_KERNEL="$kernel_dev/lib/modules/$kernelVersion/build"
            cp "$BUILT_KERNEL/Module.symvers" .
            cp "$BUILT_KERNEL/.config" .
            cp "$kernel_dev/vmlinux" .
            chmod u+w Module.symvers .config

            make -j"$NIX_BUILD_CORES" ${crossMakeFlags} modules_prepare

            # Patched in-tree modules
            make -j"$NIX_BUILD_CORES" ${crossMakeFlags} M=drivers/net/wireless/ath/ath12k modules
            make -j"$NIX_BUILD_CORES" ${crossMakeFlags} M=drivers/dma/qcom modules
            make -j"$NIX_BUILD_CORES" ${crossMakeFlags} M=drivers/spi CONFIG_SPI_QCOM_GENI=m modules
            make -j"$NIX_BUILD_CORES" ${crossMakeFlags} M=drivers/acpi modules
            make -j"$NIX_BUILD_CORES" ${crossMakeFlags} M=drivers/gpu/drm/msm modules

            # Standalone out-of-tree modules built against the prepared cross tree
            cp -r ${x1eSrc}/kernel/modules/spi-hid ./ext-spi-hid
            cp -r ${x1eSrc}/kernel/modules/ec-reboot ./ext-ec-reboot
            chmod -R u+w ./ext-spi-hid ./ext-ec-reboot

            make -j"$NIX_BUILD_CORES" ${crossMakeFlags} -C "$PWD" M="$PWD/ext-spi-hid" modules
            make -j"$NIX_BUILD_CORES" ${crossMakeFlags} -C "$PWD" M="$PWD/ext-ec-reboot" modules

            runHook postBuild
          '';

          installPhase = ''
            runHook preInstall

            extra="$out/lib/modules/$kernelVersion/extra"
            install -D -m 644 drivers/net/wireless/ath/ath12k/ath12k.ko "$extra/ath12k.ko"
            install -D -m 644 drivers/net/wireless/ath/ath12k/wifi7/ath12k_wifi7.ko "$extra/ath12k_wifi7.ko"
            install -D -m 644 drivers/dma/qcom/gpi.ko "$extra/gpi.ko"
            install -D -m 644 drivers/spi/spi-geni-qcom.ko "$extra/spi-geni-qcom.ko"
            install -D -m 644 drivers/acpi/platform_profile.ko "$extra/platform_profile.ko"
            install -D -m 644 drivers/gpu/drm/msm/msm.ko "$extra/msm.ko"
            install -D -m 644 ext-spi-hid/spi-hid.ko "$extra/spi-hid.ko"
            install -D -m 644 ext-ec-reboot/ec-reboot.ko "$extra/ec-reboot.ko"

            runHook postInstall
          '';

          postFixup = ''
            for ko in "$out/lib/modules/$kernelVersion/extra"/*.ko; do
              kmodigest "$ko"
            done
          '';

          meta = {
            description = "Out-of-tree and patched kernel modules for Surface Laptop 7 (x1e80100)";
            license = lib.licenses.gpl2Only;
            platforms = lib.platforms.linux;
          };
        }
        // lib.optionalAttrs (crossKernel ? RUST_LIB_SRC) { inherit (crossKernel) RUST_LIB_SRC; }
        // lib.optionalAttrs (crossKernel ? KRUSTFLAGS) { inherit (crossKernel) KRUSTFLAGS; }
      );
    in
    {
      # Cached upstream nixpkgs aarch64 kernel (no full kernel compilation)
      boot.kernelPackages = pkgs.linuxPackages_latest;
      boot.extraModulePackages = [ surfaceExtraModules ];

      # Software EC reset sysfs trigger (/sys/kernel/ec_reboot/reboot) if the EC
      # ever cuts touchpad/keyboard power after a bad sleep cycle.
      boot.kernelModules = [ "ec_reboot" ];

      boot.initrd = {
        includeDefaultModules = lib.mkForce false;
        systemd = {
          emergencyAccess = true;
          tpm2.enable = false;
        };
        kernelModules = [
          "msm"
          "qrtr"
          "drm_exec"
          "tcsrcc_x1e80100"
          "gpucc_x1e80100"
          "dispcc_x1e80100"
          "phy_qcom_edp"
          "panel_edp"
          "pmic_glink_altmode"
          "ps883x"
          "gpu_sched"
          "i2c_hid_of"
          "i2c_qcom_geni"
        ];
        availableKernelModules = [
          "btrfs"
          "garp"
          "mrp"
          "stp"
          "llc"
          "sch_fq_codel"
          "dmi_sysfs"
          "autofs4"
          "isofs"
          "cdc_ether"
          "onboard_usb_dev"
          "usbhid"
          "uas"
          "usb_storage"
          "snd_soc_hdmi_codec"
          "input_leds"
          "hid_generic"
          "hid"
          "nvme"
          "pm8941_pwrkey"
          "nvme_core"
          "crc_itu_t"
          "libarc4"
          "mhi"
          "qcom_spmi_temp_alarm"
          "industrialio"
          "leds_qcom_lpg"
          "qcom_pbs"
          "led_class_multicolor"
          "qcom_pon"
          "nvmem_qcom_spmi_sdam"
          "reboot_mode"
          "snd_soc_lpass_rx_macro"
          "snd_soc_lpass_wsa_macro"
          "snd_soc_lpass_tx_macro"
          "snd_soc_lpass_va_macro"
          "snd_soc_lpass_macro_common"
          "qcom_q6v5_pas"
          "qcom_pil_info"
          "qcom_q6v5"
          "snd_soc_core"
          "ac97_bus"
          "qcom_sysmon"
          "snd_pcm"
          "pinctrl_sm8550_lpass_lpi"
          "qcom_common"
          "qcom_spmi_pmic"
          "snd_timer"
          "ghash_ce"
          "pinctrl_lpass_lpi"
          "qcom_stats"
          "phy_qcom_edp"
          "i2c_qcom_geni"
          "qcom_geni_serial"
          "snd"
          "lpasscc_sc8280xp"
          "dispcc_x1e80100"
          "qcom_glink_smem"
          "icc_bwmon"
          "ucsi_glink"
          "arm_smccc_trng"
          "typec_ucsi"
          "qcom_battmgr"
          "fixed"
          "socinfo"
          "leds_gpio"
          "uio"
          "pwm_bl"
          "efi_pstore"
          "nls_iso8859_1"
          "gpucc_x1e80100"
          "tcsrcc_x1e80100"
          "qrtr"
          "msm"
          "mdt_loader"
          "ocmem"
          "drm_exec"
          "gpu_sched"
          "overlay"
          "phy_qcom_qmp_combo"
          "phy_snps_eusb2"
          "phy_qcom_eusb2_repeater"
          "phy_qcom_qmp_pcie"
          "panel_edp"
          "ps883x"
          "pmic_glink_altmode"
          "i2c_hid_of"
          "surface_aggregator"
          "surface_aggregator_registry"
          "surface_aggregator_cdev"
          "surface_acpi_notify"
          "surface_platform_profile"
          "surface_fan"
          "surface_temp"
        ];
      };

      nix.distributedBuilds = true;
      nix.buildMachines = [
        {
          hostName = "192.168.2.14";
          system = "x86_64-linux";
          sshUser = "nixremote";
          sshKey = "/home/${username}/.ssh/id_ed25519";
          publicHostKey = "c3NoLWVkMjU1MTkgQUFBQUMzTnphQzFsWkRJMU5URTVBQUFBSUhCSTAyaTk2VWdybmZmV3lpbkhUQVM0M0xROTYvRnd5NTFnS285TktrVXQgcm9vdEBuaXgtY2FjaGUK";
          maxJobs = 16;
          speedFactor = 4;
          supportedFeatures = [
            "nixos-test"
            "benchmark"
            "big-parallel"
            "kvm"
          ];
        }
      ];

      nix.settings.builders-use-substitutes = true;
    };
}
