{ config, ... }:
let
  inherit (config.flake.meta) username;
in
{
  flake.modules.nixos.wireguard = {
    networking.wg-quick.interfaces = {
      wg0 = {
        configFile = "/etc/wireguard/wg0.conf";
        autostart = false;
      };
    };

    wrappers.zsh.zshrc.content = ''
      function vpn() {
        if [[ $1 == "on" ]]; then
          sudo systemctl start wg-quick-wg0 && echo "VPN on"
        elif [[ $1 == "off" ]]; then
          sudo systemctl stop wg-quick-wg0 && echo "VPN off"
        elif [[ $1 == "restart" ]]; then
          sudo systemctl restart wg-quick-wg0 && echo "VPN restarted"
        elif [[ $1 == "status" ]]; then
          sudo wg show wg0
        else
          if systemctl is-active --quiet wg-quick-wg0; then
            sudo systemctl stop wg-quick-wg0 && echo "VPN off"
          else
            sudo systemctl start wg-quick-wg0 && echo "VPN on"
          fi
        fi
      }
    '';

    security.sudo.extraRules = [
      {
        users = [ username ];
        commands = [
          {
            command = "/run/current-system/sw/bin/systemctl start wg-quick-wg0";
            options = [ "NOPASSWD" ];
          }
          {
            command = "/run/current-system/sw/bin/systemctl stop wg-quick-wg0";
            options = [ "NOPASSWD" ];
          }
          {
            command = "/run/current-system/sw/bin/systemctl restart wg-quick-wg0";
            options = [ "NOPASSWD" ];
          }
        ];
      }
    ];
  };

  flake.modules.darwin.wireguard =
    { pkgs, ... }:
    let
      wg = "${pkgs.wireguard-tools}/bin/wg";
      wgQuick = "${pkgs.wireguard-tools}/bin/wg-quick";

      wgQuickCtl = pkgs.writeShellScript "wg-quick-wg0" ''
        set -euo pipefail

        name_file="/var/run/wireguard/wg0.name"

        real_interface() {
          [[ -f "$name_file" ]] || return 1
          local iface
          iface="$(< "$name_file")"
          [[ -n "$iface" && -S "/var/run/wireguard/$iface.sock" ]] || return 1
          [[ " $(${wg} show interfaces 2>/dev/null || true) " == *" $iface "* ]] || return 1
          printf '%s\n' "$iface"
        }

        case "''${1:-}" in
          on)
            if ! real_interface >/dev/null; then
              ${wgQuick} up wg0
            fi
            ;;
          off)
            if real_interface >/dev/null; then
              ${wgQuick} down wg0
            fi
            ;;
          restart)
            if real_interface >/dev/null; then
              ${wgQuick} down wg0
            fi
            ${wgQuick} up wg0
            ;;
          status)
            if iface="$(real_interface)"; then
              ${wg} show "$iface"
            else
              echo "VPN is off"
              exit 1
            fi
            ;;
          is-active)
            real_interface >/dev/null
            ;;
          *)
            echo "Usage: $0 {on|off|restart|status|is-active}" >&2
            exit 2
            ;;
        esac
      '';
    in
    {
      environment.systemPackages = [
        pkgs.wireguard-go
        pkgs.wireguard-tools
      ];

      wrappers.zsh.zshrc.content = ''
        function vpn() {
          if [[ $1 == "on" ]]; then
            sudo ${wgQuickCtl} on && echo "VPN on"
          elif [[ $1 == "off" ]]; then
            sudo ${wgQuickCtl} off && echo "VPN off"
          elif [[ $1 == "restart" ]]; then
            sudo ${wgQuickCtl} restart && echo "VPN restarted"
          elif [[ $1 == "status" ]]; then
            sudo ${wgQuickCtl} status
          else
            if sudo ${wgQuickCtl} is-active; then
              sudo ${wgQuickCtl} off && echo "VPN off"
            else
              sudo ${wgQuickCtl} on && echo "VPN on"
            fi
          fi
        }
      '';

      security.sudo.extraConfig = ''
        ${username} ALL=(root) NOPASSWD: ${wgQuickCtl} on, ${wgQuickCtl} off, ${wgQuickCtl} restart, ${wgQuickCtl} status, ${wgQuickCtl} is-active
      '';
    };
}
