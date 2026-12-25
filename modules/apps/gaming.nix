{ config, ... }:
let
  inherit (config.flake.meta) username;
in
{
  flake.modules.nixos.gaming =
    { pkgs, ... }:
    {
      imports = [ config.flake.modules.nixos.egl ];

      environment.systemPackages = [
        pkgs.protonup-qt
        pkgs.prismlauncher
        pkgs.mangohud
        pkgs.wineWow64Packages.stable
        pkgs.winetricks
      ];

      programs.steam = {
        enable = true;
        package = pkgs.steam.override {
          extraArgs = "-pipewire";
        };
        remotePlay.openFirewall = true;
        dedicatedServer.openFirewall = true;
        localNetworkGameTransfers.openFirewall = true;
        protontricks.enable = true;
      };

      programs.gamescope = {
        enable = true;
        enableWsi = true;
        capSysNice = false;
      };

      boot.kernelModules = [ "ntsync" ];

      programs.gamemode = {
        enable = true;
        settings = {
          general = {
            inhibit_screensaver = 0;
            renice = 10;
          };
        };
      };

      users.users.${username}.extraGroups = [ "gamemode" ];

      services.scx-loader = {
        enable = true;
        config = {
          default_sched = "scx_lavd";
          default_mode = "Gaming";
        };
      };
    };
}
