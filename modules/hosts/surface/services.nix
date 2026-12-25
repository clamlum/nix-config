{
  flake.modules.nixos.surface =
    { pkgs, ... }:
    {
      # Re-apply per-device Bluetooth public address whenever hci0 is added/reset.
      services.udev.extraRules = ''
        ACTION=="add", SUBSYSTEM=="bluetooth", KERNEL=="hci0", TAG+="systemd", ENV{SYSTEMD_WANTS}="bt-public-addr.service"
      '';

      systemd.services.bt-public-addr = {
        description = "Set stable per-device Bluetooth public address";
        wantedBy = [ "bluetooth.service" ];
        before = [ "bluetooth.service" ];
        path = [
          pkgs.bluez
          pkgs.coreutils
          pkgs.gnugrep
        ];
        serviceConfig = {
          Type = "oneshot";
          TimeoutStartSec = 45;
        };
        script = ''
          # Derive a deterministic locally-administered unicast MAC (02:xx:xx:xx:xx:xx)
          # from /etc/machine-id instead of using a public placeholder address.
          hash="$(sha256sum /etc/machine-id | cut -c1-10)"
          mac="02:''${hash:0:2}:''${hash:2:2}:''${hash:4:2}:''${hash:6:2}:''${hash:8:2}"

          for _ in $(seq 1 30); do
            if btmgmt info 2>/dev/null | grep -q '^hci0:'; then
              exit 0
            fi
            if btmgmt config 2>/dev/null | grep -q '^hci0:'; then
              timeout 10 btmgmt --index 0 public-addr "$mac" && exit 0
            fi
            sleep 1
          done
          echo "Timed out waiting for hci0 in btmgmt" >&2
          exit 1
        '';
      };

      systemd.services.trigger-touchpad = {
        description = "Trigger touchpad";
        wantedBy = [ "multi-user.target" ];
        after = [ "systemd-modules-load.service" ];
        path = [
          pkgs.systemd
          pkgs.coreutils
        ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
        };
        script = ''
          for i in $(seq 1 30); do
            if compgen -G "/sys/bus/hid/drivers/hid-multitouch/*045E:0C77*/hidraw/hidraw*" >/dev/null; then
              break
            fi
            sleep 1
          done
          udevadm settle --timeout=10
          udevadm trigger --subsystem-match=hidraw --action=add
          udevadm settle --timeout=10
        '';
      };
    };
}
