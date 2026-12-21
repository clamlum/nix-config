{ config, ... }:
let
  inherit (config.flake.meta) username;
in
{
  flake.modules.homeManager.quickshell =
    {
      lib,
      osConfig,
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
            --set-default WALLPAPER_PATH ${lib.escapeShellArg osConfig.vars.wallpaperPath}
          wrapProgram $out/bin/quickshell \
            --unset QT_QPA_PLATFORMTHEME \
            --set-default WALLPAPER_PATH ${lib.escapeShellArg osConfig.vars.wallpaperPath}
        '';
      };
    in
    {
      home.packages = [
        quickshell-wrapped
        pkgs.jq
        pkgs.inotify-tools
        pkgs.libnotify
      ];

      home.file.".config/quickshell" = {
        source = builtins.filterSource (
          path: type: baseNameOf path != ".qmlls.ini"
        ) ../../resources/quickshell;
        recursive = true;
      };
    };

  flake.modules.nixos.quickshell = {
    home-manager.users.${username}.imports = [
      config.flake.modules.homeManager.quickshell
    ];
  };
}
