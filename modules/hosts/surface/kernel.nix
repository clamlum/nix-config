{ inputs, config, ... }:
let
  inherit (config.flake.meta) username;
  x1eSrc = inputs.x1e-nixos;
  hibernatePatchDir = ../../../resources/surface/hibernate-patches;

  hibernatePatchNames = builtins.sort builtins.lessThan (
    builtins.filter (n: builtins.match ".*\\.patch" n != null) (
      builtins.attrNames (builtins.readDir hibernatePatchDir)
    )
  );

  surfaceKernelPatches =
    [
      {
        name = "ath12k-disable-rfkill";
        patch = "${x1eSrc}/kernel/modules/ath12k/disable-rfkill.patch";
      }
      {
        name = "platform-profile-no-acpi-7.3";
        patch = ../../../resources/surface/platform-profile-no-acpi-7.3.patch;
      }
      {
        name = "qcom-gpi-qspi";
        patch = "${x1eSrc}/kernel/modules/qcom-qspi/gpi.patch";
      }
      {
        name = "spi-geni-qcom-7.3";
        patch = ../../../resources/surface/spi-geni-qcom-7.3.patch;
      }
      {
        name = "msm-vrr-avr-7.3";
        patch = ../../../resources/surface/msm-vrr-avr-7.3.patch;
      }
      {
        name = "arm-scmi-no-turbo-without-sustained-freq";
        patch = ../../../resources/surface/arm-scmi-no-turbo-without-sustained-freq.patch;
      }
    ]
    ++ map (name: {
      name = builtins.replaceStrings [ ".patch" ] [ "" ] name;
      patch = hibernatePatchDir + "/${name}";
    }) hibernatePatchNames;
in
{
  flake.modules.nixos.surface =
    {
      pkgs,
      lib,
      ...
    }:
    let
      crossPkgs = import pkgs.path {
        localSystem = "x86_64-linux";
        crossSystem = "aarch64-linux";
      };

      baseCrossKernel = crossPkgs.linuxPackages_latest.kernel;

      surfaceKernel = baseCrossKernel.override {
        ignoreConfigErrors = true;
        kernelPatches = baseCrossKernel.kernelPatches ++ surfaceKernelPatches;
        structuredExtraConfig = with crossPkgs.lib.kernel; {
          HIBERNATION = yes;
          STRICT_DEVMEM = no;
          IO_STRICT_DEVMEM = no;
          SPI_QCOM_GENI = module;
          SURFACE_PLATFORMS = yes;
          SURFACE_AGGREGATOR = module;
          SURFACE_AGGREGATOR_BUS = yes;
          SURFACE_AGGREGATOR_REGISTRY = module;
          SURFACE_AGGREGATOR_CDEV = module;
          SURFACE_AGGREGATOR_TABLET_SWITCH = module;
          SURFACE_ACPI_NOTIFY = module;
          SURFACE_PLATFORM_PROFILE = module;
          SENSORS_SURFACE_FAN = module;
          SENSORS_SURFACE_TEMP = module;
          SERIAL_DEV_BUS = yes;
          SERIAL_DEV_CTRL_TTYPORT = yes;
        };
      };

      crossMakeFlags = lib.escapeShellArgs surfaceKernel.commonMakeFlags;

      # Standalone out-of-tree modules built against the custom kernel
      # (all in-tree patched drivers are compiled directly into surfaceKernel).
      surfaceExtraModules = crossPkgs.stdenv.mkDerivation (
        {
          pname = "surface-extra-modules";
          inherit (surfaceKernel) version;
          dontUnpack = true;
          dontConfigure = true;
          enableParallelBuilding = true;

          nativeBuildInputs = surfaceKernel.nativeBuildInputs ++ [
            crossPkgs.buildPackages.kmodigest
          ];
          depsBuildBuild = [ crossPkgs.buildPackages.stdenv.cc ];
          hardeningDisable = [
            "pic"
            "format"
          ];

          kernel_dev = surfaceKernel.dev;
          kernelVersion = surfaceKernel.modDirVersion;

          buildPhase = ''
            runHook preBuild

            BUILT_KERNEL="$kernel_dev/lib/modules/$kernelVersion/build"
            cp -r ${x1eSrc}/kernel/modules/spi-hid ./ext-spi-hid
            cp -r ${x1eSrc}/kernel/modules/ec-reboot ./ext-ec-reboot
            chmod -R u+w ./ext-spi-hid ./ext-ec-reboot

            make -j"$NIX_BUILD_CORES" ${crossMakeFlags} -C "$BUILT_KERNEL" M="$PWD/ext-spi-hid" modules
            make -j"$NIX_BUILD_CORES" ${crossMakeFlags} -C "$BUILT_KERNEL" M="$PWD/ext-ec-reboot" modules

            runHook postBuild
          '';

          installPhase = ''
            runHook preInstall

            extra="$out/lib/modules/$kernelVersion/extra"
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
            description = "Out-of-tree spi-hid and ec-reboot modules for Surface Laptop 7 (x1e80100)";
            license = lib.licenses.gpl2Only;
            platforms = lib.platforms.linux;
          };
        }
        // lib.optionalAttrs (surfaceKernel ? RUST_LIB_SRC) {
          inherit (surfaceKernel) RUST_LIB_SRC;
        }
        // lib.optionalAttrs (surfaceKernel ? KRUSTFLAGS) {
          inherit (surfaceKernel) KRUSTFLAGS;
        }
      );
    in
    {
      # Cross-compiled on nix-cache (x86_64-linux -> aarch64-linux) with the
      # Snapdragon X1 hibernation patch series (2280-2299), GIC LPI fixed region,
      # and Surface Laptop 7 hardware patches.
      boot.kernelPackages = lib.recurseIntoAttrs (crossPkgs.linuxPackagesFor surfaceKernel);
      boot.extraModulePackages = [ surfaceExtraModules ];

      # Software EC reset sysfs trigger (/sys/kernel/ec_reboot/reboot) and
      # out-of-tree SPI-HID touchpad driver.
      boot.kernelModules = [
        "ec_reboot"
        "spi-hid"
      ];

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
