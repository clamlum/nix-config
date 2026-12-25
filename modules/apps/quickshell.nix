{ config, ... }:
let
  topConfig = config;
  inherit (topConfig.flake.meta) username;
in
{
  flake.modules.homeManager.quickshell =
    {
      osConfig,
      pkgs,
      ...
    }:
    let
      hostConfig = {
        inherit (osConfig.quickshell)
          barAutohideOutputs
          barSmartAutohideOutputs
          lockAutohideOutputs
          lockAutohideTimeout
          crosshairOutputs
          ;
      };
    in
    {
      home.packages = [
        osConfig.quickshell.package
        pkgs.libnotify
      ];

      home.file.".config/quickshell" = {
        source = builtins.filterSource (
          path: _type: baseNameOf path != ".qmlls.ini"
        ) ../../resources/quickshell;
        recursive = true;
      };

      home.file.".config/quickshell/host.json".text = builtins.toJSON hostConfig;
    };

  flake.modules.nixos.quickshell =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      quickshell-wrapped = pkgs.symlinkJoin {
        name = "quickshell-wrapped";
        paths = [ pkgs.quickshell ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          wrapProgram $out/bin/qs \
            --unset QT_QPA_PLATFORMTHEME \
            --set-default WALLPAPER_PATH ${lib.escapeShellArg config.vars.wallpaperPath}
          wrapProgram $out/bin/quickshell \
            --unset QT_QPA_PLATFORMTHEME \
            --set-default WALLPAPER_PATH ${lib.escapeShellArg config.vars.wallpaperPath}
        '';
      };
    in
    {
      options.quickshell = {
        package = lib.mkOption {
          type = lib.types.package;
          default = quickshell-wrapped;
          description = "Wrapped Quickshell package used across session, swayidle, and greetd.";
        };
        barAutohideOutputs = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = "Outputs where the Quickshell bar always autohides.";
        };
        barSmartAutohideOutputs = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = "Outputs where the Quickshell bar autohides when windows are open.";
        };
        lockAutohideOutputs = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = "Outputs blanked after idle timeout on the lock screen.";
        };
        lockAutohideTimeout = lib.mkOption {
          type = lib.types.number;
          default = 10;
          description = "Idle timeout in seconds before blanking lockAutohideOutputs.";
        };
        crosshairOutputs = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = "Outputs where the Quickshell crosshair overlay can appear.";
        };
      };

      config.home-manager.users.${username}.imports = [
        topConfig.flake.modules.homeManager.quickshell
      ];
    };
}
