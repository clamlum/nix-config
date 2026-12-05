{ config, ... }:
let
  inherit (config.flake.meta) username;
in
{
  flake.overlays.epic-games-launcher = _final: prev: {
    epic-games-launcher = prev.epic-games-launcher.override {
      extraEnv = {
        PROTON_ENABLE_WAYLAND = "1";
        PROTON_USE_NTSYNC = "1";
        AMD_VULKAN_ICD = "RADV";
      };
    };
  };

  flake.modules.nixos.gaming =
    { pkgs, ... }:
    {
      nixpkgs.overlays = [ config.flake.overlays.epic-games-launcher ];

      environment.systemPackages = [
        pkgs.protonup-qt
        pkgs.prismlauncher
        pkgs.jdk25
        pkgs.mangohud
        pkgs.wineWow64Packages.stable
        pkgs.winetricks
        pkgs.epic-games-launcher
      ];

      programs.steam = {
        enable = true;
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

      programs.firejail.enable = true;

      boot.kernelModules = [ "ntsync" ];

      programs.gamemode = {
        enable = true;
        settings = {
          general = {
            inhibit_screensaver = 0;
            renice = 10;
          };
          gpu = {
            apply_gpu_optimisations = "accept-responsibility";
            gpu_device = 1;
            amd_performance_level = "high";
          };
        };
      };

      users.users.${username}.extraGroups = [ "gamemode" ];

      services.scx-loader = {
        enable = true;
        config = {
          default_sched = "scx_lavd";
          default_Mode = "Gaming";
        };
      };
    };
}
