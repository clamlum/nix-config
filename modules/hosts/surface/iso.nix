{ inputs, config, ... }:
let
  inherit (config.flake.modules) nixos;
in
{
  flake.modules.nixos.surface-iso =
    {
      config,
      lib,
      pkgs,
      modulesPath,
      ...
    }:
    let
      dtbName = config.hardware.deviceTree.name;
      dtbIsoPath = "/boot/dtbs/${dtbName}";
      kernelIsoPath = "/boot/${lib.removePrefix "/" (toString config.boot.kernelPackages.kernel)}/${config.system.boot.loader.kernelFile}";
      initrdIsoPath = "/boot/${lib.removePrefix "/" (toString config.system.build.initialRamdisk)}/${config.system.boot.loader.initrdFile}";
      baseKernelParams = "init=${config.system.build.toplevel}/init ${toString config.boot.kernelParams}";

      menuEntry =
        {
          name,
          extraParams ? "",
        }:
        ''
          menuentry '${name}' {
            terminal_output console
            linux ${kernelIsoPath} \''${isoboot} ${baseKernelParams} ${extraParams}
            initrd ${initrdIsoPath}
            devicetree ${dtbIsoPath}
          }
        '';

      efiDir =
        pkgs.runCommand "surface-iso-efi-directory"
          {
            nativeBuildInputs = [ pkgs.buildPackages.grub2_efi ];
            strictDeps = true;
          }
          ''
            mkdir -p $out/EFI/BOOT
            touch $out/EFI/nixos-installer-image

            MODULES=(
              "fat"
              "iso9660"
              "part_gpt"
              "part_msdos"
              "normal"
              "boot"
              "linux"
              "fdt"
              "extcmd"
              "configfile"
              "loopback"
              "chain"
              "halt"
              "efifwsetup"
              "efi_gop"
              "ls"
              "search"
              "search_label"
              "search_fs_uuid"
              "search_fs_file"
              "echo"
              "serial"
              "gfxterm"
              "test"
              "loadenv"
              "all_video"
              "videoinfo"
            )

            grub-mkimage \
              --directory=${pkgs.grub2_efi}/lib/grub/${pkgs.grub2_efi.grubTarget} \
              -o $out/EFI/BOOT/BOOT${lib.toUpper pkgs.stdenv.hostPlatform.efiArch}.EFI \
              -p /EFI/BOOT \
              -O ${pkgs.grub2_efi.grubTarget} \
              ''${MODULES[@]}

            cat <<EOF > $out/EFI/BOOT/grub.cfg
            set timeout=${toString config.boot.loader.timeout}

            search --set=root --file /EFI/nixos-installer-image

            terminal_output console
            terminal_input console
            set menu_color_normal=cyan/blue
            set menu_color_highlight=white/blue

            if [ \''${iso_path} ]; then
              set isoboot="findiso=\''${iso_path}"
            fi

            ${menuEntry { name = "Surface Laptop 7 NixOS Installer"; }}
            ${menuEntry {
              name = "Surface Laptop 7 NixOS Installer (Copy to RAM)";
              extraParams = "copytoram";
            }}
            ${menuEntry {
              name = "Surface Laptop 7 NixOS Installer (Debug)";
              extraParams = "debug";
            }}

            menuentry 'Firmware Setup' {
              fwsetup
            }

            menuentry 'Shutdown' {
              halt
            }
            EOF

            grub-script-check $out/EFI/BOOT/grub.cfg
          '';

      efiImg =
        pkgs.runCommand "surface-iso-efi-image"
          {
            nativeBuildInputs = [
              pkgs.buildPackages.mtools
              pkgs.buildPackages.libfaketime
              pkgs.buildPackages.dosfstools
            ];
            strictDeps = true;
          }
          ''
            mkdir ./contents && cd ./contents
            mkdir -p ./EFI/BOOT
            cp -rp "${efiDir}"/EFI/BOOT/{grub.cfg,*.EFI} ./EFI/BOOT

            find . -exec touch --date=2000-01-01 {} +

            usage_size=$(( $(du -s --block-size=1M --apparent-size . | tr -cd '[:digit:]') * 1024 * 1024 ))
            image_size=$(( ($usage_size * 110) / 100 ))
            block_size=$((1024 * 1024))
            image_size=$(( ($image_size / $block_size + 1) * $block_size ))
            truncate --size=$image_size "$out"
            mkfs.vfat --invariant -i 12345678 -n EFIBOOT "$out"

            for d in $(find EFI -type d | sort); do
              faketime "2000-01-01 00:00:00" mmd -i "$out" "::/$d"
            done

            for f in $(find EFI -type f | sort); do
              mcopy -pvm -i "$out" "$f" "::/$f"
            done

            fsck.vfat -vn "$out"
          '';

      upstreamMakeIsoScript = builtins.readFile "${modulesPath}/../lib/make-iso9660-image.sh";
      patchedMakeIsoScript =
        builtins.replaceStrings
          [ "-isohybrid-gpt-basdat" ]
          [
            "-append_partition 2 0xef ${efiImg} -appended_part_as_gpt -iso_mbr_part_type 0x00"
          ]
          upstreamMakeIsoScript;
      makeIsoScript =
        assert lib.assertMsg (
          patchedMakeIsoScript != upstreamMakeIsoScript
        ) "surface-iso: expected '-isohybrid-gpt-basdat' in make-iso9660-image.sh";
        pkgs.writeText "make-surface-iso9660-image.sh" patchedMakeIsoScript;

      isoContents =
        (builtins.filter (
          entry:
          entry.target != "/boot/efi.img"
          && entry.target != "/EFI"
          && entry.target != "/EFI/BOOT/efi-background.png"
          && entry.target != "/EFI/BOOT/grub-theme"
        ) config.isoImage.contents)
        ++ [
          {
            source = efiImg;
            target = "/boot/efi.img";
          }
          {
            source = "${efiDir}/EFI";
            target = "/EFI";
          }
          {
            source = "${config.hardware.deviceTree.package}/${dtbName}";
            target = dtbIsoPath;
          }
        ];
    in
    {
      imports = [
        "${modulesPath}/installer/cd-dvd/installation-cd-minimal.nix"
        nixos.surface-x1e
        nixos.surface-kernel
        nixos.surface-firmware
      ];

      nixpkgs.config.allowUnfree = true;

      networking.hostName = "surface-installer";
      networking.networkmanager.enable = true;

      # Ensure both USB-A (phy_qcom_qmp_usb + phy_nxp_ptn3222) and USB-C
      # (phy_qcom_qmp_combo + phy_qcom_eusb2_repeater + ucsi_glink + qcom_q6v5_pas)
      # enumerate USB storage immediately in stage 1.
      boot.initrd.kernelModules = [
        "phy_nxp_ptn3222"
        "phy_qcom_qmp_usb"
        "phy_qcom_qmp_combo"
        "phy_snps_eusb2"
        "phy_qcom_eusb2_repeater"
        "qcom_spmi_pmic"
        "qcom_q6v5_pas"
        "ucsi_glink"
        "typec_ucsi"
        "uas"
      ];

      boot.initrd.availableKernelModules = [
        "phy_nxp_ptn3222"
        "phy_qcom_qmp_usb"
        "clk_spmi_pmic_div"
        "qcom_usb_vbus_regulator"
        "dm_mod"
        "exfat"
        "ntfs3"
        "isofs"
        "squashfs"
        "overlay"
        "uas"
        "usb_storage"
        "nls_cp437"
        "nls_utf8"
        "surface_hid"
        "surface_hid_core"
      ];

      boot.kernelParams = [
        "fw_devlink.sync_state=timeout"
      ];

      boot.loader.grub.memtest86.enable = lib.mkForce false;

      services.iptsd.enable = true;

      services.openssh = {
        enable = true;
        settings = {
          PasswordAuthentication = false;
          KbdInteractiveAuthentication = false;
          PermitRootLogin = "prohibit-password";
        };
      };

      users.users.nixos.openssh.authorizedKeys.keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIH/sXIx+I7BCq6T4QfiEWqvh+E1d9+y4CrTijURf5Wsq clamt"
      ];
      users.users.root.openssh.authorizedKeys.keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIH/sXIx+I7BCq6T4QfiEWqvh+E1d9+y4CrTijURf5Wsq clamt"
      ];

      console.font = "${pkgs.terminus_font}/share/consolefonts/ter-v32n.psf.gz";

      nix.settings = {
        experimental-features = [
          "nix-command"
          "flakes"
        ];
        extra-substituters = [ "https://cache.clamlum.com?priority=10" ];
        extra-trusted-public-keys = [
          "cache.clamlum.com-1:8FNflsyvXRtarHntCPX5SGPyvXo/ESXgnauOfv0P2Pw="
        ];
      };

      environment.systemPackages = with pkgs; [
        git
        vim
        btrfs-progs
        parted
        gptfdisk
        dosfstools
        nvme-cli
        usbutils
        pciutils
        htop
        tmux
      ];

      isoImage = {
        volumeID = "nixos-surface-installer";
        squashfsCompression = "zstd -Xcompression-level 6";
        grubTheme = null;
      };

      image.baseName = lib.mkForce "nixos-surface-${config.system.nixos.label}-${pkgs.stdenv.hostPlatform.system}";

      system.build.isoImage = lib.mkForce (
        (pkgs.callPackage "${modulesPath}/../lib/make-iso9660-image.nix" {
          inherit (config.isoImage) compressImage volumeID;
          contents = isoContents;
          isoName = "${config.image.baseName}.iso";
          bootable = false;
          bootImage = "";
          syslinux = null;
          squashfsContents = config.isoImage.storeContents;
          squashfsCompression = config.isoImage.squashfsCompression;
          efiBootable = true;
          efiBootImage = "boot/efi.img";
        }).overrideAttrs
          {
            buildCommandPath = makeIsoScript;
          }
      );

      system.stateVersion = "26.11";
    };

  flake.nixosConfigurations.surface-iso = inputs.nixpkgs.lib.nixosSystem {
    system = "aarch64-linux";
    modules = [ nixos.surface-iso ];
  };

  flake.packages.aarch64-linux.surface-iso =
    config.flake.nixosConfigurations.surface-iso.config.system.build.isoImage;
}
