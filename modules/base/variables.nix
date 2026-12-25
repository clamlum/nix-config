{ config, ... }:
let
  inherit (config.flake.meta) username;
in
{
  flake.modules.nixos.variables =
    { lib, ... }:
    {
      options.vars = {
        wallpaperPath = lib.mkOption {
          type = lib.types.str;
          description = "Path to the wallpaper image";
        };
        configPath = lib.mkOption {
          type = lib.types.str;
          description = "Path to the nix-config directory";
        };
      };

      config = {
        vars.wallpaperPath = "/home/${username}/Pictures/wallpapers/353544.jpg";
        vars.configPath = "/home/${username}/nix-config";
      };
    };
}
