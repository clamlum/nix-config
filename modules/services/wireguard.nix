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
        case "''${1:-}" in
          on)
            sudo systemctl start wg-quick-wg0 && echo "VPN on"
            ;;
          off)
            sudo systemctl stop wg-quick-wg0 && echo "VPN off"
            ;;
          restart)
            sudo systemctl restart wg-quick-wg0 && echo "VPN restarted"
            ;;
          status)
            sudo /run/current-system/sw/bin/wg show wg0
            ;;
          "")
            if systemctl is-active --quiet wg-quick-wg0; then
              sudo systemctl stop wg-quick-wg0 && echo "VPN off"
            else
              sudo systemctl start wg-quick-wg0 && echo "VPN on"
            fi
            ;;
          *)
            echo "Usage: vpn [on|off|restart|status]" >&2
            return 2
            ;;
        esac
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
          {
            command = "/run/current-system/sw/bin/wg show wg0";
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
      wgConfig = "/etc/wireguard/wg0.conf";

      wgQuickCtl = pkgs.writeShellScript "wg-quick-wg0" ''
        set -euo pipefail

        export PATH="${pkgs.wireguard-go}/bin:/usr/sbin:/sbin:/usr/bin:/bin"
        export WG_QUICK_USERSPACE_IMPLEMENTATION="${pkgs.wireguard-go}/bin/wireguard-go"

        name_file="/var/run/wireguard/wg0.name"
        cfg_file="${wgConfig}"

        verify_config() {
          if [[ ! -f "$cfg_file" || -L "$cfg_file" ]]; then
            echo "Error: $cfg_file must be a regular file" >&2
            exit 1
          fi
          local owner perms
          owner="$(/usr/bin/stat -f '%u:%g' "$cfg_file")"
          perms="$(/usr/bin/stat -f '%Lp' "$cfg_file")"
          if [[ "$owner" != "0:0" || "$perms" != "600" ]]; then
            echo "Error: $cfg_file must be owned by root:wheel (0:0) with mode 0600 (got $owner mode $perms)" >&2
            exit 1
          fi
        }

        real_interface() {
          [[ -f "$name_file" ]] || return 1
          local iface
          iface="$(< "$name_file")"
          [[ "$iface" =~ ^utun[0-9]+$ ]] || return 1
          [[ -S "/var/run/wireguard/$iface.sock" ]] || return 1
          [[ " $(${wg} show interfaces 2>/dev/null || true) " == *" $iface "* ]] || return 1
          printf '%s\n' "$iface"
        }

        case "''${1:-}" in
          on)
            verify_config
            if ! real_interface >/dev/null; then
              ${wgQuick} up "$cfg_file"
            fi
            ;;
          off)
            verify_config
            if real_interface >/dev/null; then
              ${wgQuick} down "$cfg_file"
            fi
            ;;
          restart)
            verify_config
            if real_interface >/dev/null; then
              ${wgQuick} down "$cfg_file"
            fi
            ${wgQuick} up "$cfg_file"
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
          case "''${1:-}" in
            on)
              sudo ${wgQuickCtl} on && echo "VPN on"
              ;;
            off)
              sudo ${wgQuickCtl} off && echo "VPN off"
              ;;
            restart)
              sudo ${wgQuickCtl} restart && echo "VPN restarted"
              ;;
            status)
              sudo ${wgQuickCtl} status
              ;;
            "")
              if sudo ${wgQuickCtl} is-active; then
                sudo ${wgQuickCtl} off && echo "VPN off"
              else
                sudo ${wgQuickCtl} on && echo "VPN on"
              fi
              ;;
            *)
              echo "Usage: vpn [on|off|restart|status]" >&2
              return 2
              ;;
          esac
        }
      '';

      security.sudo.extraConfig = ''
        ${username} ALL=(root) NOPASSWD: ${wgQuickCtl} on, ${wgQuickCtl} off, ${wgQuickCtl} restart, ${wgQuickCtl} status, ${wgQuickCtl} is-active
      '';
    };
}
