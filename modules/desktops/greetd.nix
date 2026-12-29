{ config, ... }:
let
  inherit (config.flake.meta) username;
in
{
  flake.modules.nixos.greetd =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    let
      users = lib.attrNames (lib.filterAttrs (_: u: u.isNormalUser) config.users.users);

      sessionDir = "${config.services.displayManager.sessionData.desktops}/share/wayland-sessions";

      greeterData =
        pkgs.runCommand "greeter-data.json"
          {
            nativeBuildInputs = [ pkgs.jq ];
            usersJson = builtins.toJSON users;
            shellCmd = "${config.programs.zsh.package}/bin/zsh";
          }
          ''
            shopt -s nullglob
            for f in ${sessionDir}/*.desktop; do
              name=$(sed -n 's/^Name=//p' "$f" | head -n1)
              exec=$(sed -n 's/^Exec=//p' "$f" | head -n1)
              jq -n --arg name "$name" --arg exec "$exec" '{
                name: $name,
                command: ($exec | split(" ") | map(select(startswith("%") | not)))
              }'
            done | jq -s . > sessions.json

            jq -n \
              --argjson users "$usersJson" \
              --slurpfile sessions sessions.json \
              --arg shell "$shellCmd" '{
                users: $users,
                sessions: ($sessions[0] + [{ name: "shell", command: [$shell, "-l"] }])
              }' > $out
          '';

      copyWallpaperScript = pkgs.writeShellScript "greeter-wallpaper-copy" ''
        set -euo pipefail
        src=${lib.escapeShellArg config.vars.wallpaperPath}
        dst="/var/lib/greeter/wallpaper.d/wallpaper"
        if [ -f "$src" ] && [ ! -L "$src" ]; then
          ${pkgs.coreutils}/bin/install -m 0640 "$src" "$dst.tmp"
          ${pkgs.coreutils}/bin/mv -f "$dst.tmp" "$dst"
        fi
      '';
    in
    {
      options.greeter.scale = lib.mkOption {
        type = lib.types.str;
        default = "1";
        description = "QT_SCALE_FACTOR for the quickshell greetd greeter.";
      };

      config = {
        systemd.services.greeter-wallpaper = {
          wantedBy = [ "multi-user.target" ];
          before = [ "greetd.service" ];
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
            User = username;
            Group = "greeter";
            ExecStart = "-${copyWallpaperScript}";
          };
        };

        systemd.tmpfiles.rules = [
          "d /var/lib/greeter 0755 greeter greeter -"
          "d /var/lib/greeter/wallpaper.d 0750 ${username} greeter -"
        ];

        services.greetd = {
          enable = true;
          settings.default_session = {
            user = "greeter";
            command = "${pkgs.cage}/bin/cage -d -s -m last -- env QT_SCALE_FACTOR=${config.greeter.scale} QT_WAYLAND_DISABLE_WINDOWDECORATION=1 WALLPAPER_PATH=/var/lib/greeter/wallpaper.d/wallpaper GREETER_DATA=${greeterData} GREETER_STATE=/var/lib/greeter/state.json ${config.quickshell.package}/bin/quickshell -p ${../../resources/quickshell}/greeter.qml";
          };
        };
      };
    };
}
