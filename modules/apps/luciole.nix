{
  inputs,
  config,
  lib,
  ...
}:
let
  topConfig = config;
in
{
  perSystem =
    { pkgs, ... }:
    {
      wrappers.packages.luciole = lib.mkIf (!pkgs.stdenv.hostPlatform.isLinux) true;
    };

  flake.wrappers.luciole =
    {
      config,
      lib,
      pkgs,
      wlib,
      ...
    }:
    let
      # Palette derived from Quickshell (#0c0f1b, #4ea1ff, #6c8aff, #c8c8e6, #44475a),
      # WezTerm (#161828, #ffffff), and Fuzzel/Mako (#1f2134, #b4d7ff).
      darkPalette = {
        primary = "#4ea1ff";
        on_primary = "#0c0f1b";
        primary_container = "#243e66";
        on_primary_container = "#d8ecff";

        secondary = "#6c8aff";
        on_secondary = "#0c0f1b";
        secondary_container = "#2c345c";
        on_secondary_container = "#d4dcff";

        tertiary = "#b4d7ff";
        on_tertiary = "#0c0f1b";
        tertiary_container = "#2b4561";
        on_tertiary_container = "#e3f2ff";

        error = "#ff7a85";
        on_error = "#2a060b";
        error_container = "#691822";
        on_error_container = "#ffd9dc";

        surface = "#0c0f1b";
        surface_container_low = "#161828";
        surface_container = "#1f2134";
        surface_container_high = "#282b42";
        surface_container_highest = "#2f324a";
        on_surface = "#c8c8e6";
        on_surface_variant = "#9b9ec0";

        outline_variant = "#363952";
        hover = "#44475a";
        on_hover = "#ffffff";
        shadow = "#000000";
        scrim = "#000000";
      };
    in
    {
      imports = [ wlib.modules.default ];

      package = inputs.luciole.packages.${pkgs.stdenv.hostPlatform.system}.default;

      filesToPatch = [
        "share/applications/*.desktop"
        "share/dbus-1/services/*.service"
      ];

      constructFiles = {
        config = {
          relPath = "etc/luciole/config.toml";
          format = "toml";
          value = {
            schema_version = 1;
            browser = {
              color_scheme = "dark";
              view_mode = "list";
              remember_folder_views = true;
              show_hidden = true;
              hidden_last = true;
              drop_action = "move";
              always_show_tab_bar = false;
            };
          };
        };

        colors = {
          relPath = "etc/luciole/colors.toml";
          format = "toml";
          value = {
            colors = darkPalette;
            dark = darkPalette;
          };
        };
      };

      buildCommand.validateConfig = {
        data = ''
          ${lib.getExe config.package} config validate ${config.constructFiles.config.path}
        '';
        after = [ "constructFiles" ];
      };

      runShell = [
        {
          name = "LUCIOLE_SYNC_CONFIG";
          data = ''
            case "''${1:-}" in
              --preview-metadata-worker|--thumbnail-worker|config|completions|-h|--help|-v|--version) ;;
              *)
                _luciole_cfg_base="''${XDG_CONFIG_HOME:-''${HOME:+$HOME/.config}}"
                if [ -n "$_luciole_cfg_base" ] && ${pkgs.coreutils}/bin/mkdir -p "$_luciole_cfg_base/luciole" 2>/dev/null; then
                  ${pkgs.coreutils}/bin/ln -sfn ${lib.escapeShellArg config.constructFiles.config.path} "$_luciole_cfg_base/luciole/config.toml" 2>/dev/null || true
                  ${pkgs.coreutils}/bin/ln -sfn ${lib.escapeShellArg config.constructFiles.colors.path} "$_luciole_cfg_base/luciole/colors.toml" 2>/dev/null || true
                fi
                ;;
            esac
          '';
        }
      ];

      meta.platforms = lib.platforms.linux;
    };

  flake.modules.nixos.luciole = {
    imports = [
      topConfig.flake.wrappers.luciole.install
    ];

    services.gvfs.enable = true;

    wrappers.luciole.enable = true;
  };
}
