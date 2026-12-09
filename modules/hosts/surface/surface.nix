{ inputs, config, ... }:
let
  inherit (config.flake.meta) username;
  inherit (config.flake.modules) generic nixos;

  # Strip removed `boot.initrd.systemd.enable` from upstream x1e-nixos kernel module
  x1eKernelModule =
    { pkgs, lib, ... }@args:
    let
      m = inputs.x1e-nixos.nixosModules.kernel args;
    in
    m
    // {
      boot = m.boot // {
        initrd = m.boot.initrd // {
          systemd = builtins.removeAttrs m.boot.initrd.systemd [ "enable" ];
        };
      };
    };
in
{
  flake.modules.nixos.surface =
    { pkgs, lib, ... }:
    {
      imports = [
        inputs.home-manager.nixosModules.home-manager
        x1eKernelModule
        inputs.x1e-nixos.nixosModules.kernel-modules
        inputs.x1e-nixos.nixosModules.boot
        inputs.x1e-nixos.nixosModules.hardware

        # Base
        generic.nix-settings
        generic.pkgs-global
        nixos.configuration
        nixos.variables
        nixos.home
        nixos.pkgs-linux
        nixos.pkgs-laptop

        # Apps & Terminals
        generic.zed
        generic.kopuz
        nixos.wezterm
        nixos.fuzzel
        nixos.quickshell
        nixos.luciole

        # Shell
        generic.zsh
        generic.git
        generic.nix-shell

        # Desktops & DM
        nixos.mango
        nixos.greetd

        # Services
        nixos.fonts
        nixos.audio
        nixos.gtk
        nixos.qt
        nixos.libinput
        nixos.icons
        nixos.mako
        nixos.wireguard
      ];

      home-manager.users.${username}.home.file.".config/mango/device.conf".source =
        ../../../resources/mango/surface.conf;

      boot.loader.systemd-boot.enable = true;
      boot.loader.efi.canTouchEfiVariables = true;

      networking.hostName = "surface";

      greeter.scale = "1.6";

      nixpkgs.overlays = [
        inputs.custom-pkgs.overlays.default
        (final: prev: {
          iptsd = prev.iptsd.overrideAttrs (old: {
            version = "3.1.0-fork";
            src = final.fetchFromGitHub {
              owner = "andreasbjorshol";
              repo = "iptsd";
              rev = "master";
              hash = "sha256-qBFcjLICzlqv0M8qT3g3RmEqrr8hP/y7saAoffT5C3U=";
            };
            patches = [ ];
            env = (old.env or { }) // {
              PKG_CONFIG_SYSTEMD_SYSTEMDSLEEPDIR = "${placeholder "out"}/lib/systemd/system-sleep";
            };
          });
        })
      ];

      boot.loader.systemd-boot.extraFiles = lib.mkForce (
        let
          fw = "firmware/qcom/x1e80100/microsoft/Romulus";
          src = "${pkgs.x1e80100-firmware}/lib/firmware/qcom/x1e80100/microsoft/Romulus";
        in
        {
          "${fw}/qcadsp8380.mbn" = "${src}/qcadsp8380.mbn";
          "${fw}/adsp_dtbs.elf" = "${src}/adsp_dtbs.elf";
          "${fw}/qccdsp8380.mbn" = "${src}/qccdsp8380.mbn";
          "${fw}/cdsp_dtbs.elf" = "${src}/cdsp_dtbs.elf";
        }
      );

      powerManagement.resumeCommands = ''
        ${pkgs.systemd}/bin/udevadm trigger --subsystem-match=hidraw --action=add
      '';

      hardware.graphics = {
        enable = true;
        enable32Bit = false;
      };

      hardware.deviceTree.overlays = [
        {
          name = "enable-iris";
          dtsText = ''
            /dts-v1/;
            /plugin/;
            / {
              compatible = "microsoft,romulus13";
            };
            &{/soc@0/video-codec@aa00000} {
              status = "okay";
            };
          '';
        }
      ];

      specialisation = lib.mkForce { };

      services.iptsd.enable = true;

      systemd.tpm2.enable = false;

      boot.kernelPatches = [
        {
          name = "tools-types-u128";
          patch = ../../../resources/surface/tools-types-u128.patch;
        }
      ];

      boot.initrd.kernelModules = [
        "qrtr_smd"
        "qcom_pd_mapper"
      ];

      boot.kernelModules = [ "qcom_pd_mapper" ];

      environment.systemPackages = [
        pkgs.brightnessctl
        pkgs.btop
        pkgs.cifs-utils
      ];

      services.upower.enable = true;

      hardware.bluetooth.enable = true;

      services.blueman.enable = true;

      services.udev.extraRules = ''
        ACTION=="add", SUBSYSTEM=="backlight", KERNEL=="apple-panel-bl", \
          RUN+="${pkgs.coreutils}/bin/chown root:video /sys/class/backlight/%k/brightness", \
          RUN+="${pkgs.coreutils}/bin/chmod 777 /sys/class/backlight/%k/brightness"

        ACTION=="add", SUBSYSTEM=="leds", KERNEL=="kbd_backlight", \
          RUN+="${pkgs.coreutils}/bin/chown root:video /sys/class/leds/%k/brightness", \
          RUN+="${pkgs.coreutils}/bin/chmod 777 /sys/class/leds/%k/brightness"
      '';

      programs.virt-manager.enable = true;

      programs.moonlight-qt.enable = true;

      fileSystems."/mnt/music" = {
        device = "//host.media.local/music";
        fsType = "cifs";
        options = [
          "credentials=/etc/secrets/smb"
          "nofail"
          "x-systemd.automount"
          "x-systemd.mount-timeout=5"
          "soft"
          "uid=1000"
          "gid=100"
          "file_mode=0755"
          "dir_mode=0755"
        ];
      };

      system.stateVersion = "26.11";
    };

  flake.nixosConfigurations.surface = inputs.nixpkgs.lib.nixosSystem {
    system = "aarch64-linux";
    modules = [ nixos.surface ];
  };
}
