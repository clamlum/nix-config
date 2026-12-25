{
  flake.modules.nixos.surface =
    { pkgs, lib, ... }:
    let
      # Adapted from Omarchy PR #20078 (Birk Skyum) for Snapdragon X1 laptops:
      # cleanly tears down Wi-Fi (ath12k), SPI touchpad chain (spi_hid ->
      # spi_geni_qcom, releasing gpi DMA channels so gpi re-initializes them
      # cleanly on resume), SPMI PMIC edge-IRQ drivers (qcom_spmi_temp_alarm ->
      # qcom_spmi_adc5_gen3, working around spmi-pmic-arb unmasking IRQs after
      # cold power-off without re-programming QPNPINT_REG_SET_TYPE to EDGE,
      # which otherwise causes a 50k+ IRQ/sec hard-IRQ storm on CPU 0), gpio-keys
      # (whose built-in instance in the initrd loading kernel switches PDC pin 70
      # from dual-edge to rising-edge-only during quiesce when wakeup is enabled,
      # leaving lid-close undetected after restore), and Qualcomm DSPs
      # (qcom_q6v5_pas) before hibernation while userspace is still running (so
      # PipeWire releases the sound card). Bluetooth (hci0) stays open so kernel
      # patches 2286-2288 auto-recover it across restore.
      hibernateDriversScript = pkgs.writeShellApplication {
        name = "surface-qcom-hibernate-drivers";
        runtimeInputs = [
          pkgs.coreutils
          pkgs.gnugrep
          pkgs.kmod
          pkgs.systemd
          pkgs.util-linux
        ];
        text = ''
          set +e
          state=/run/surface-qcom-hibernate
          pm_async=/sys/power/pm_async
          sys=/sys
          asound=/proc/asound
          watchdog=/dev/watchdog0
          drivers="$sys/bus/platform/drivers"
          modules="$sys/module"
          macro_drivers=(rx_macro tx_macro va_macro wsa_macro)
          # gpi is [permanent] (no module_exit) and only programs hardware on
          # channel allocation; unloading spi_hid + spi_geni_qcom frees its DMA
          # channels before hibernation and reallocates them cleanly on resume.
          spi_modules=(spi_hid spi_geni_qcom)
          # spmi-pmic-arb lacks hibernate restore of QPNPINT_REG_SET_TYPE; on cold
          # restore qpnpint_irq_unmask() enables these IRQs while PMIC hardware is
          # reset to LEVEL mode, saturating CPU 0 at 100% hard-IRQ. Unloading and
          # reloading re-runs qpnpint_irq_set_type() (and qpnp_tm_init()).
          spmi_modules=(qcom_spmi_temp_alarm qcom_spmi_adc5_gen3)

          log() {
            echo "surface-qcom-hibernate: $*"
          }

          bound_devices() {
            local entry
            for entry in "$drivers/$1"/*; do
              [[ -L $entry && ''${entry##*/} != "module" ]] && echo "''${entry##*/}"
            done
          }

          bound() {
            [[ -e $drivers/$1/$2 ]]
          }

          speakers() {
            local device count=0
            for device in "$sys"/bus/soundwire/devices/sdw:*; do
              [[ -e $device/driver ]] && ((count++))
            done
            echo "$count"
          }

          card_up() {
            local id
            for id in "$asound"/card*/id; do
              [[ -f $id && $(<"$id") == "$1" ]] && return 0
            done
            return 1
          }

          wifi_modules() {
            local interface module holder
            for interface in "$sys"/class/net/*; do
              [[ -d $interface/wireless ]] || continue
              module=$(readlink -f "$interface/device/driver/module")
              module=''${module##*/}
              [[ $module == ath1[12]k* ]] || continue
              for holder in "$modules/$module"/holders/*; do
                [[ -e $holder ]] && echo "''${holder##*/}"
              done
              echo "$module"
              return
            done
          }

          watchdog_on() {
            [[ -c $watchdog ]] || return 0
            : >"$state.wd"
            (
              exec 3>"$watchdog" || exit 0
              while [[ -e $state.wd ]]; do
                printf '.' >&3
                sleep 2
              done
              printf 'V' >&3
            ) &
          }

          watchdog_off() {
            rm -f -- "$state.wd"
            wait 2>/dev/null
          }

          restore_dsps() {
            local i count wanted driver device id

            log "loading qcom_q6v5_pas"
            timeout 60 modprobe qcom_q6v5_pas || log "loading qcom_q6v5_pas failed"

            wanted=$(wc -l <"$state/macros")
            for ((i = 0; i < 60; i++)); do
              count=0
              while read -r driver device; do
                bound "$driver" "$device" && ((count++))
              done <"$state/macros"
              ((count == wanted)) && break
              sleep 1
            done
            log "LPASS macros bound: $count of $wanted"

            sleep 2
            while read -r device; do
              if ! bound qcom-soundwire "$device"; then
                log "binding $device"
                echo "$device" >"$drivers/qcom-soundwire/bind" 2>/dev/null
              fi
            done <"$state/soundwire"

            wanted=$(<"$state/speakers")
            for ((i = 0; i < 30; i++)); do
              count=$(speakers)
              ((count >= wanted)) && break
              sleep 1
            done
            log "speakers bound: $count of $wanted"

            sleep 2
            while read -r driver device id; do
              if ! card_up "$id"; then
                log "binding sound card $id again"
                echo "$device" >"$drivers/$driver/unbind" 2>/dev/null
                sleep 1
                echo "$device" >"$drivers/$driver/bind" 2>/dev/null
                for ((i = 0; i < 10; i++)); do
                  card_up "$id" && break
                  sleep 1
                done
              fi
              if card_up "$id"; then
                log "sound card $id is back"
              else
                log "sound card $id did not come back"
              fi
            done <"$state/cards"
          }

          restore() {
            local -a wifi spi spmi
            local i module

            [[ -s $state/pm_async ]] && cat "$state/pm_async" >"$pm_async"
            watchdog_on

            # Bring Wi-Fi back first so connectivity recovers even if a later
            # module reload stalls.
            if [[ -s $state/wifi ]]; then
              mapfile -t wifi <"$state/wifi"
              if ((''${#wifi[@]} > 1)); then
                unset 'wifi[-1]'
              fi
              for module in "''${wifi[@]}"; do
                if [[ ! -d $modules/$module ]]; then
                  log "loading $module"
                  timeout 30 modprobe "$module" || log "loading $module failed"
                fi
              done
              for ((i = 0; i < 10; i++)); do
                [[ -n $(wifi_modules) ]] && break
                sleep 1
              done
            fi

            if [[ -e $state/dsps && ! -d $modules/qcom_q6v5_pas ]]; then
              restore_dsps
            fi

            if [[ -s $state/spi ]]; then
              mapfile -t spi <"$state/spi"
              for ((i = ''${#spi[@]} - 1; i >= 0; i--)); do
                module=''${spi[i]}
                if [[ ! -d $modules/$module ]]; then
                  log "loading $module"
                  timeout 30 modprobe "$module" || log "loading $module failed"
                fi
              done
              for ((i = 0; i < 20; i++)); do
                if compgen -G "$sys/bus/hid/drivers/hid-multitouch/*045E:0C77*/hidraw/hidraw*" >/dev/null; then
                  break
                fi
                sleep 0.5
              done
              udevadm settle --timeout=5 || true
              udevadm trigger --subsystem-match=hidraw --action=add || true
            fi

            if [[ -s $state/spmi ]]; then
              mapfile -t spmi <"$state/spmi"
              for ((i = ''${#spmi[@]} - 1; i >= 0; i--)); do
                module=''${spmi[i]}
                if [[ ! -d $modules/$module ]]; then
                  log "loading $module"
                  timeout 30 modprobe "$module" || log "loading $module failed"
                fi
              done
            fi

            # Rebind gpio-keys so gpio_keys_probe() re-requests GPIO 2 (lid switch)
            # with IRQF_TRIGGER_RISING | IRQF_TRIGGER_FALLING, restoring PDC pin 70
            # from rising-edge-only back to dual-edge, while keeping wakeup disabled.
            if [[ -e $state/gpio_keys ]] && ! bound gpio-keys gpio-keys; then
              log "rebinding gpio-keys"
              echo gpio-keys >"$drivers/gpio-keys/bind" 2>/dev/null || log "rebinding gpio-keys failed"
              if [[ -w $sys/devices/platform/gpio-keys/power/wakeup ]]; then
                echo disabled >"$sys/devices/platform/gpio-keys/power/wakeup"
              fi
            fi

            watchdog_off
            rm -rf -- "$state"
          }

          unload_failed() {
            log "unloading $1 failed, aborting hibernation"
            restore
            exit 1
          }

          note_sound_chain() {
            local driver device card
            for driver in "''${macro_drivers[@]}"; do
              bound_devices "$driver" | while read -r device; do
                echo "$driver $device"
              done
            done >"$state/macros"
            bound_devices qcom-soundwire >"$state/soundwire"
            speakers >"$state/speakers"
            for card in "$sys"/class/sound/card*; do
              [[ -f $card/id && -e $card/device/driver ]] || continue
              driver=$(readlink -f "$card/device/driver")
              device=$(readlink -f "$card/device")
              [[ ''${driver%/*} == "$(readlink -f "$drivers")" ]] && echo "''${driver##*/} ''${device##*/} $(<"$card/id")"
            done >"$state/cards"
          }

          case ''${1:-} in
            pre)
              rm -rf -- "$state"
              mkdir -p -- "$state"
              cat "$pm_async" >"$state/pm_async"
              echo 0 >"$pm_async"

              # Prevent WCN7850 PCIe WAKE# (GPIO 148 / IRQ 256) from firing and
              # aborting hibernation once ath12k powers off WCN7850.
              if [[ -w $sys/bus/pci/devices/0004:00:00.0/power/wakeup ]]; then
                echo disabled >"$sys/bus/pci/devices/0004:00:00.0/power/wakeup"
              fi

              if bound gpio-keys gpio-keys; then
                : >"$state/gpio_keys"
                echo gpio-keys >"$drivers/gpio-keys/unbind" 2>/dev/null || log "unbinding gpio-keys failed"
              fi

              mapfile -t wifi < <(wifi_modules)
              if ((''${#wifi[@]})); then
                printf '%s\n' "''${wifi[@]}" >"$state/wifi"
                timeout 30 modprobe -r "''${wifi[@]}" || unload_failed "''${wifi[0]}"
              fi

              systemctl stop 'iptsd@*.service' 2>/dev/null || true
              for module in "''${spi_modules[@]}"; do
                if [[ -d $modules/$module ]]; then
                  echo "$module" >>"$state/spi"
                  timeout 30 modprobe -r "$module" || unload_failed "$module"
                fi
              done

              for module in "''${spmi_modules[@]}"; do
                if [[ -d $modules/$module ]]; then
                  echo "$module" >>"$state/spmi"
                  timeout 30 modprobe -r "$module" || unload_failed "$module"
                fi
              done

              if [[ -d $modules/qcom_q6v5_pas ]]; then
                note_sound_chain
                : >"$state/dsps"
                timeout 60 modprobe -r qcom_q6v5_pas || unload_failed qcom_q6v5_pas
              fi
              log "ready to hibernate"
              ;;
            post)
              if [[ -d $state ]]; then
                restore
                log "drivers restored"
              fi
              ;;
            *)
              echo "usage: $0 pre|post" >&2
              exit 2
              ;;
          esac
        '';
      };

      # Handle suspend-then-hibernate transition (only when actually entering
      # hibernate, not the initial suspend phase) and recover if hibernation
      # aborts mid-way leaving surface-qcom-hibernate.service active.
      hibernateRecoverHook = pkgs.writeShellScript "surface-qcom-hibernate-recover" ''
        if [[ $2 == "suspend-then-hibernate" && ''${SYSTEMD_SLEEP_ACTION:-} == "hibernate" ]]; then
          if [[ $1 == "pre" ]]; then
            ${lib.getExe hibernateDriversScript} pre || true
          elif [[ $1 == "post" ]]; then
            ${lib.getExe hibernateDriversScript} post || true
          fi
        fi

        if [[ $1 == "post" ]]; then
          case ''${SYSTEMD_SLEEP_ACTION:-$2} in
            hibernate | hybrid-sleep | suspend-then-hibernate)
              if ${pkgs.systemd}/bin/systemctl is-active --quiet surface-qcom-hibernate.service; then
                ${pkgs.systemd}/bin/systemd-run --quiet --no-block --collect --on-active=10 \
                  ${pkgs.systemd}/bin/systemctl --no-block stop surface-qcom-hibernate.service || true
              fi
              ;;
          esac
        fi
      '';
    in
    {
      systemd.sleep.settings.Sleep.HibernateMode = "shutdown";

      # Match systemd-suspend: avoid freezing user.slice before kernel task freeze.
      systemd.services.systemd-hibernate.environment.SYSTEMD_SLEEP_FREEZE_USER_SESSIONS = "false";
      systemd.services.systemd-hybrid-sleep.environment.SYSTEMD_SLEEP_FREEZE_USER_SESSIONS = "false";
      systemd.services.systemd-suspend-then-hibernate.environment.SYSTEMD_SLEEP_FREEZE_USER_SESSIONS =
        "false";

      environment.etc."systemd/system-sleep/surface-qcom-hibernate-recover" = {
        source = hibernateRecoverHook;
        mode = "0755";
      };

      systemd.services.surface-qcom-hibernate = {
        description = "Stop Snapdragon X1 DSPs, Wi-Fi, SPI touchpad, SPMI IRQ, and lid drivers around hibernation";
        before = [
          "sleep-actions.service"
          "sleep.target"
          "systemd-hibernate.service"
          "systemd-hybrid-sleep.service"
        ];
        wantedBy = [
          "hibernate.target"
          "hybrid-sleep.target"
        ];
        requiredBy = [
          "systemd-hibernate.service"
          "systemd-hybrid-sleep.service"
        ];
        unitConfig.StopWhenUnneeded = true;
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          ExecStart = "${lib.getExe hibernateDriversScript} pre";
          ExecStop = "${lib.getExe hibernateDriversScript} post";
          TimeoutStartSec = 300;
          TimeoutStopSec = 300;
        };
      };
    };
}
