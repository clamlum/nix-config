{
  flake.modules.nixos.surface =
    { pkgs, ... }:
    {
      systemd.services.bt-public-addr = {
        description = "Set stable Bluetooth public address";
        wantedBy = [ "bluetooth.service" ];
        before = [ "bluetooth.service" ];
        path = [
          pkgs.bluez
          pkgs.coreutils
          pkgs.gnugrep
        ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          TimeoutStartSec = 45;
        };
        script = ''
          for i in $(seq 1 30); do
            if btmgmt info 2>/dev/null | grep -q '^hci0:'; then
              exit 0
            fi
            if btmgmt config 2>/dev/null | grep -q '^hci0:'; then
              timeout 10 btmgmt --index 0 public-addr 02:11:22:33:44:55 && exit 0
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
