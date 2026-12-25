{ inputs, config, ... }:
let
  inherit (config.flake.meta) username;
  inherit (config.flake.modules) generic nixos;

  # Replace upstream `mem_sleep_default=s2idle` with `deep` (configured below).
  # Keep `clk_ignore_unused` and `pd_ignore_unused` — required on x1e80100 because
  # modular drivers (such as phy_qcom_qmp_pcie for NVMe) load in initrd after
  # late_initcall_sync would otherwise gate their UEFI-initialized clocks/GDSCs.
  x1eBootModule =
    { pkgs, lib, ... }@args:
    let
      m = inputs.x1e-nixos.nixosModules.boot args;
    in
    m
    // {
      boot = m.boot // {
        kernelParams = builtins.filter (
          p: p != "mem_sleep_default=s2idle" && p != "iomem=relaxed"
        ) m.boot.kernelParams;
      };
    };

  # Upstream Linux 7.3+ already includes the Surface SAM node in x1e80100-microsoft-romulus.dtsi
  x1eHardwareModule =
    { config, lib, pkgs, ... }@args:
    let
      m = inputs.x1e-nixos.nixosModules.hardware args;
    in
    m
    // {
      config = m.config // {
        hardware = m.config.hardware // {
          deviceTree = m.config.hardware.deviceTree // {
            overlays = builtins.filter (
              o: o.name != "surface-laptop-7-sam"
            ) m.config.hardware.deviceTree.overlays;
          };
        };
      };
    };
in
{
  flake.modules.nixos.surface-x1e =
    { lib, ... }:
    {
      imports = [
        x1eBootModule
        x1eHardwareModule
      ];

      nixpkgs.overlays = [
        inputs.custom-pkgs.overlays.default
        (final: prev: {
          x1e80100-firmware = prev.x1e80100-firmware.overrideAttrs (_: {
            version = "26100_26.101.6391.0";
            src = final.fetchurl {
              url = "https://mirror.clamlum.com/surface/SurfaceLaptop7_ARM_Win11_26100_26.101.6391.0.msi";
              hash = "sha256-TEZAIF+hgcx6ybwUw1kD0xR1N8virolAuirejnriUwU=";
            };
          });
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

      specialisation = lib.mkForce { };

      systemd.tpm2.enable = false;
      boot.initrd.systemd.tpm2.enable = false;

      boot.initrd.kernelModules = [
        "qrtr_smd"
        "qcom_pd_mapper"
      ];

      boot.kernelModules = [ "qcom_pd_mapper" ];
    };

  flake.modules.nixos.surface =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    let
      setSchedutilRateLimit = pkgs.writeShellScript "set-schedutil-rate-limit" ''
        for f in /sys/devices/system/cpu/cpufreq/policy*/schedutil/rate_limit_us; do
          [ -w "$f" ] && printf '1000\n' > "$f"
        done
      '';
    in
    {
      imports = [
        inputs.home-manager.nixosModules.home-manager
        nixos.surface-x1e
        nixos.surface-kernel
        nixos.surface-firmware
        # nixos.surface-lanzaboote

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
        generic.rio
        nixos.fuzzel
        nixos.quickshell
        nixos.luciole
        nixos.steam-arm64

        # Shell
        generic.zsh
        generic.git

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
        nixos.wireguard
      ];

      home-manager.users.${username} = {
        home.file.".config/mango/device.conf".source = ../../../resources/mango/surface.conf;

        services.swayidle.timeouts = [
          {
            timeout = 300;
            command = "${config.quickshell.package}/bin/qs ipc call lock activate";
          }
          {
            timeout = 360;
            command = "${pkgs.wlopm}/bin/wlopm --off '*'";
            resumeCommand = "${pkgs.wlopm}/bin/wlopm --on '*'";
          }
          {
            timeout = 900;
            command = "${pkgs.systemd}/bin/systemctl suspend";
          }
        ];
      };

      boot.loader.systemd-boot = {
        enable = true;
        editor = false;
        edk2-uefi-shell.enable = lib.mkForce false;
        # /boot ESP is 511 MiB (~485 MiB free after Qualcomm firmware); each
        # aarch64 kernel (~70 MiB) + initrd (~42 MiB) takes ~115 MiB, so cap
        # boot entries at 3 to leave headroom during rebuilds.
        configurationLimit = 3;
      };
      boot.loader.efi.canTouchEfiVariables = true;

      # Use PSCI deep sleep (offlines secondary CPUs) and allow fw_devlink sync_state
      # to time out past driverless devices (3d6a000.gmu, 1dfa000.crypto) so DDR and
      # USB QMP PHYs can power-collapse during suspend.
      # Leave PCIe ASPM on [default] (already enables L1 on both NVMe and WCN7850;
      # `powersave` turns on `clkpm=1` on WD SN740 NVMe and causes continuous AER RxErrs).
      boot.kernelParams = [
        "mem_sleep_default=deep"
        "fw_devlink.sync_state=timeout"
        "quiet"
      ];

      boot.consoleLogLevel = lib.mkForce 4;

      networking.hostName = "surface";

      services.openssh.openFirewall = false;
      networking.nftables.enable = true;
      networking.firewall = {
        enable = true;
        interfaces."wg0" = {
          allowedTCPPorts = [
            22
            27036
            27037
            27040
          ];
          allowedUDPPorts = [
            27031
            27032
            27033
            27034
            27035
            27036
          ];
          allowedTCPPortRanges = [
            {
              from = 1714;
              to = 1764;
            }
          ];
          allowedUDPPortRanges = [
            {
              from = 1714;
              to = 1764;
            }
          ];
        };
        extraInputRules = ''
          ip saddr 192.168.2.0/24 tcp dport { 22, 1714-1764, 27036, 27037, 27040 } accept
          ip saddr 192.168.2.0/24 udp dport { 1714-1764, 27031-27036 } accept
        '';
      };

      greeter.scale = "1.5";

      quickshell = {
        barSmartAutohideOutputs = [ "eDP-1" ];
        lockAutohideOutputs = [ "eDP-1" ];
      };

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

      # Avoid racing surface-qcom-hibernate.service during hibernation:
      # surface-qcom-hibernate runs Before=sleep-actions.service and owns
      # spi_hid + spi_geni_qcom + ath12k across hibernation. Only run the
      # suspend-only hooks here when not hibernating.
      powerManagement = {
        powerDownCommands = ''
          if [ ! -d /run/surface-qcom-hibernate ]; then
            # Out-of-tree spi-hid has no suspend/resume PM callbacks; tear it down cleanly.
            ${pkgs.systemd}/bin/systemctl stop 'iptsd@*.service' 2>/dev/null || true
            ${pkgs.kmod}/bin/modprobe -r spi_hid 2>/dev/null || true

            # Guard against wedged ath12k_wifi7_pci (-110 / ESHUTDOWN) aborting suspend in a loop.
            dev="0004:01:00.0"
            drv_link="/sys/bus/pci/devices/$dev/driver"
            flag="/run/surface-ath12k-guard.driver"
            ${pkgs.coreutils}/bin/rm -f "$flag"
            if [ -L "$drv_link" ] && ${pkgs.systemd}/bin/journalctl -b 0 --since "120 seconds ago" --no-pager -q 2>/dev/null \
              | ${pkgs.gnugrep}/bin/grep -qE 'ath12k_pci_pm_suspend.*returns -110|ath12k_wifi7_pci 0004:01:00\.0: failed to suspend core: -110|wl.*Cannot send after transport endpoint shutdown'; then
              drv="$(${pkgs.coreutils}/bin/basename "$(${pkgs.coreutils}/bin/readlink -f "$drv_link")")"
              ${pkgs.util-linux}/bin/logger -t surface-ath12k-guard "ath12k wedged (-110/ESHUTDOWN); unbinding $dev from $drv before suspend"
              if printf '%s' "$dev" > "$drv_link/unbind"; then
                printf '%s\n' "$drv" > "$flag"
              fi
            fi
          fi
        '';

        resumeCommands = ''
          if [ ! -d /run/surface-qcom-hibernate ]; then
            # Re-probe spi-hid touchpad and wait for hidraw enumeration so iptsd reattaches.
            ${pkgs.kmod}/bin/modprobe spi-hid 2>/dev/null || true
            for _ in $(${pkgs.coreutils}/bin/seq 1 20); do
              if compgen -G "/sys/bus/hid/drivers/hid-multitouch/*045E:0C77*/hidraw/hidraw*" >/dev/null; then
                break
              fi
              ${pkgs.coreutils}/bin/sleep 0.25
            done
            ${pkgs.systemd}/bin/udevadm settle --timeout=5 || true
            ${pkgs.systemd}/bin/udevadm trigger --subsystem-match=hidraw --action=add || true
          fi

          # Re-apply schedutil rate_limit_us after deep-sleep secondary CPU cluster re-online.
          ${setSchedutilRateLimit} || true

          # Rebind ath12k_wifi7_pci if it was unbound by the pre-suspend guard.
          dev="0004:01:00.0"
          drv_link="/sys/bus/pci/devices/$dev/driver"
          flag="/run/surface-ath12k-guard.driver"
          if [ -r "$flag" ]; then
            drv="$(${pkgs.coreutils}/bin/cat "$flag")"
            ${pkgs.coreutils}/bin/rm -f "$flag"
            ${pkgs.coreutils}/bin/sleep 1
            if [ -w "/sys/bus/pci/drivers/$drv/bind" ] && [ ! -L "$drv_link" ]; then
              ${pkgs.util-linux}/bin/logger -t surface-ath12k-guard "rebinding $dev to $drv after resume"
              printf '%s' "$dev" > "/sys/bus/pci/drivers/$drv/bind" || true
            fi
          fi
        '';
      };

      # Avoid freezing user graphical sessions in systemd before the kernel freezes tasks
      # (prevents compositor/lockscreen lockups on suspend/resume handoff).
      systemd.services.systemd-suspend.environment.SYSTEMD_SLEEP_FREEZE_USER_SESSIONS = "false";

      # Give swayidle/quickshell extra headroom to finish locking before sleep, and
      # ignore single power-button presses (power button is the sole wake source).
      services.logind.settings.Login = {
        InhibitDelayMaxSec = 15;
        HandlePowerKey = "ignore";
        HandlePowerKeyLongPress = "poweroff";
      };

      services.power-profiles-daemon.enable = true;

      # Log suspend/resume phases and wake IRQs in journalctl, and raise schedutil
      # rate_limit_us from 45us to 1000us (Qualcomm SCMI v2.0 firmware 0x20000 drops
      # fast-channel frequency requests spaced closer than ~500us).
      systemd.tmpfiles.rules = [
        "w /sys/power/pm_debug_messages - - - - 1"
        "w /sys/devices/system/cpu/cpufreq/policy*/schedutil/rate_limit_us - - - - 1000"
      ];

      hardware.graphics = {
        enable = true;
        enable32Bit = false;
      };

      # Disabled until qcvss8380.mbn (from Surface Pro 11 MSI) is packaged and
      # `firmware-name = "qcom/x1e80100/microsoft/Romulus/qcvss8380.mbn";` is set;
      # without it, qcom-iris fails probe with -22 while leaving video HW powered on.
      # hardware.deviceTree.overlays = [
      #   {
      #     name = "enable-iris";
      #     dtsText = ''
      #       /dts-v1/;
      #       /plugin/;
      #       / {
      #         compatible = "microsoft,romulus13";
      #       };
      #       &{/soc@0/video-codec@aa00000} {
      #         status = "okay";
      #         firmware-name = "qcom/x1e80100/microsoft/Romulus/qcvss8380.mbn";
      #       };
      #     '';
      #   }
      # ];

      services.iptsd = {
        enable = true;
        config = {
          Touchpad = {
            DisableOnPalm = true;
            ButtonDebounceMs = 40;
          };
          Contacts = {
            Neutral = "average";
            NeutralValue = 10;
            PeakSuppressionRadius = 2;
            PeakSuppressionFactor = 0.25;
            ActivationThreshold = 20;
            DeactivationThreshold = 16;
            PositionThresholdMin = 0.008;
            SizeThresholdMax = 1.0;
            OrientationThresholdMax = 90;
          };
        };
      };

      environment.systemPackages = [
        pkgs.brightnessctl
        pkgs.btop
        pkgs.kdePackages.kdeconnect-kde
        pkgs.wlopm
      ];

      services.upower = {
        enable = true;
        criticalPowerAction = "PowerOff";
      };

      hardware.bluetooth.enable = true;

      services.udev.extraRules = ''
        # Prevent spurious ~17-36s wakeups (lid switch + USB D+ lines) and empty-port
        # ss_phy_irq storms under fw_devlink.sync_state=timeout. Only the power button
        # (pmic_pwrkey) will wake the laptop from suspend.
        ACTION=="add|change|bind", SUBSYSTEM=="platform", KERNEL=="gpio-keys", ATTR{power/wakeup}="disabled"
        ACTION=="add|change", SUBSYSTEM=="platform", KERNEL=="a400000.usb", ATTR{power/wakeup}="disabled"
        ACTION=="add|change", SUBSYSTEM=="platform", KERNEL=="a600000.usb", ATTR{power/wakeup}="disabled"
        ACTION=="add|change", SUBSYSTEM=="platform", KERNEL=="a800000.usb", ATTR{power/wakeup}="disabled"

        # Prevent WCN7850 PCIe WAKE# (GPIO 148 / IRQ 256) from firing and aborting
        # hibernation once ath12k powers down WCN7850 via pwrseq.
        ACTION=="add|change", SUBSYSTEM=="pci", KERNEL=="0004:00:00.0", ATTR{power/wakeup}="disabled"

        # Enable runtime PM across the full Qualcomm USB stack (dwc3-qcom, xhci-hcd,
        # and QMP USB/combo PHYs) so idle USB controllers and GDSCs can power-collapse.
        ACTION=="add|change|bind", SUBSYSTEM=="platform", DRIVER=="dwc3-qcom", ATTR{power/control}="auto", ATTR{power/autosuspend_delay_ms}="200"
        ACTION=="add|change|bind", SUBSYSTEM=="platform", DRIVER=="xhci-hcd", ATTR{power/control}="auto"
        ACTION=="add|change|bind", SUBSYSTEM=="platform", DRIVER=="qcom-qmp-usb-phy", ATTR{power/control}="auto"
        ACTION=="add|change|bind", SUBSYSTEM=="platform", DRIVER=="qcom-qmp-combo-phy", ATTR{power/control}="auto"

        # Ensure schedutil rate_limit_us=1000 is applied if scmi-cpufreq binds after tmpfiles.
        ACTION=="add|change|bind", SUBSYSTEM=="scmi_protocol", DRIVER=="scmi-cpufreq", \
          RUN+="${setSchedutilRateLimit}"

        ACTION=="add", SUBSYSTEM=="backlight", KERNEL=="backlight", \
          RUN+="${pkgs.coreutils}/bin/chown root:video /sys/class/backlight/%k/brightness", \
          RUN+="${pkgs.coreutils}/bin/chmod 0664 /sys/class/backlight/%k/brightness"

        ACTION=="add", SUBSYSTEM=="leds", KERNEL=="kbd_backlight", \
          RUN+="${pkgs.coreutils}/bin/chown root:video /sys/class/leds/%k/brightness", \
          RUN+="${pkgs.coreutils}/bin/chmod 0664 /sys/class/leds/%k/brightness"
      '';

      programs.virt-manager.enable = true;

      programs.moonlight-qt.enable = true;

      boot.supportedFilesystems = [ "nfs" ];

      fileSystems."/mnt/share" = {
        device = "192.168.2.20:/mnt/drive/media/library";
        fsType = "nfs4";
        options = [
          "_netdev"
          "soft"
          "timeo=30"
          "retrans=2"
          "x-systemd.automount"
          "noauto"
          "x-systemd.idle-timeout=600"
          "x-systemd.mount-timeout=10s"
          "nofail"
          "x-gvfs-show"
        ];
      };

      nix.distributedBuilds = true;
      nix.buildMachines = [
        {
          hostName = "192.168.2.14";
          system = "x86_64-linux";
          sshUser = "nixremote";
          sshKey = "/etc/nix/builder_ed25519";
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

      system.stateVersion = "26.11";
    };

  flake.nixosConfigurations.surface = inputs.nixpkgs.lib.nixosSystem {
    system = "aarch64-linux";
    modules = [ nixos.surface ];
  };
}
