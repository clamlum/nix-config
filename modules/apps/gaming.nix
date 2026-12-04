{ config, ... }:
{
  flake.overlays.epic-games-launcher = _final: prev: {
    epic-games-launcher = prev.epic-games-launcher.override {
      extraEnv = {
        PROTON_ENABLE_WAYLAND = "1";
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
    };
}
