{ inputs, config, ... }:
let
  inherit (config.flake.meta) username;
in
{
  flake.modules.nixos.mango =
    { pkgs, lib, ... }:
    let
      screencastChooser = pkgs.writeShellApplication {
        name = "quickshell-screencast-chooser";
        runtimeInputs = [
          pkgs.coreutils
          pkgs.fuzzel
          pkgs.gnused
          pkgs.jq
          pkgs.quickshell
        ];
        text = ''
          tmp="$(mktemp -d "''${XDG_RUNTIME_DIR:-/tmp}/xdpw-qs-XXXXXX")"
          reader=""
          watchdog=""
          cleanup() {
            [ -n "$watchdog" ] && kill "$watchdog" 2>/dev/null || true
            [ -n "$reader" ] && kill "$reader" 2>/dev/null || true
            rm -rf "$tmp"
          }
          trap cleanup EXIT

          cat > "$tmp/request.json"
          mkfifo "$tmp/response"

          qs_pid="$(qs list 2>/dev/null | sed -n 's/^[[:space:]]*Process ID:[[:space:]]*//p' | head -n 1 || true)"

          if ! qs ipc call screencast open "$tmp/request.json" "$tmp/response" >/dev/null 2>&1; then
            choice="$(jq -r '
              (.outputs[]? | "Monitor: \(.name)"),
              (.toplevels[]? | "Window: \(.identifier)\t\(.title // .app_id // .identifier)")
            ' "$tmp/request.json" | fuzzel --dmenu --prompt 'Share: ' || true)"
            if [ -n "$choice" ]; then
              printf '%s\npersist=0\n' "''${choice%%$'\t'*}"
            fi
            exit 0
          fi

          cat "$tmp/response" &
          reader=$!

          if [ -n "$qs_pid" ]; then
            (
              while kill -0 "$qs_pid" 2>/dev/null; do
                sleep 0.5
              done
              kill "$reader" 2>/dev/null || true
            ) &
            watchdog=$!
          fi

          wait "$reader" 2>/dev/null || true
        '';
      };
    in
    {
      imports = [
        inputs.mangowm.nixosModules.mango
      ];

      programs.mango = {
        enable = true;
        package =
          inputs.mangowm.packages.${pkgs.stdenv.hostPlatform.system}.mango.overrideAttrs
            (old: {
              patches = (old.patches or [ ]) ++ [
                ../../resources/mango/gesture-pan-direction.patch
                ../../resources/mango/sloppy-focus-wait-animation.patch
                ../../resources/mango/move-tag.patch
              ];
            });
      };

      environment.systemPackages = [
        pkgs.gcr_3
        pkgs.grim
        pkgs.slurp
        pkgs.swaybg
        pkgs.wtype
        pkgs.jq
      ];

      services.logind.settings.Login.HandleLidSwitch = "suspend";

      systemd.user.targets.mango-session = {
        description = "mango compositor session";
        bindsTo = [ "graphical-session.target" ];
        wants = [ "graphical-session-pre.target" ];
        after = [ "graphical-session-pre.target" ];
      };

      nixpkgs.overlays = [
        (_final: prev: {
          xdg-desktop-portal-wlr = prev.xdg-desktop-portal-wlr.overrideAttrs (old: {
            patches = (old.patches or [ ]) ++ [
              ../../resources/mango/xdpw-chooser-persist.patch
            ];
          });
        })
      ];

      xdg.portal = {
        enable = true;
        extraPortals = [ pkgs.xdg-desktop-portal-gtk ];

        config.mango = {
          default = [ "gtk" ];
          "org.freedesktop.impl.portal.ScreenCast" = [ "wlr" ];
          "org.freedesktop.impl.portal.Screenshot" = [ "wlr" ];
        };

        wlr = {
          enable = true;
          settings.screencast = {
            chooser_type = "json";
            chooser_cmd = lib.getExe screencastChooser;
          };
        };
      };

      services.gnome.gnome-keyring.enable = true;

      security.polkit.enablePkexecWrapper = true;
      security.soteria.enable = true;
      systemd.user.services.polkit-soteria.serviceConfig.ExecStart = lib.mkForce (
        lib.getExe (
          pkgs.writeShellApplication {
            name = "soteria-session";
            runtimeInputs = [
              pkgs.coreutils
              pkgs.systemd
            ];
            text = ''
              session_id="$(loginctl show-user "$(id -un)" -p Display --value || true)"
              if [ -n "$session_id" ]; then
                export XDG_SESSION_ID="$session_id"
              fi
              exec ${lib.getExe pkgs.soteria}
            '';
          }
        )
      );

      home-manager.users.${username} = {
        home.file = {
          ".config/mango/config.conf".source = ../../resources/mango/config.conf;
        };

        services.swayidle = {
          enable = true;
          events = {
            lock = "${pkgs.quickshell}/bin/qs ipc call lock activate";
            before-sleep = "${pkgs.bash}/bin/sh -c '${pkgs.quickshell}/bin/qs ipc call lock activate; ${pkgs.coreutils}/bin/sleep 0.5'";
          };
          timeouts = lib.mkDefault [ ];
        };
      };
    };
}
