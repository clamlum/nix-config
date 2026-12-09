{ config, inputs, ... }:
{
  flake.overlays.epic-games-launcher =
    _final: prev:
    let
      unwrapped = prev.epic-games-launcher.unwrapped;

      egl-umu = prev.runCommand "egl-umu" { } ''
        install -Dm755 ${inputs.egl-umu}/egl-umu $out/bin/egl-umu
        substituteInPlace $out/bin/egl-umu \
          --replace-fail '#!/bin/bash' '#!/usr/bin/env bash' \
          --replace-fail 'EpicGamesLauncher|egl-bin)' 'EpicGamesLauncher|.EpicGamesLauncher-wrapped|egl-bin)'
      '';
    in
    {
      epic-games-launcher = prev.steam.buildRuntimeEnv {
        pname = "epic-games-launcher";
        inherit (prev.epic-games-launcher) version meta;

        extraPkgs =
          p:
          with p;
          [
            unwrapped
            egl-umu
            umu-launcher-unwrapped
            python3
            curl
            diffutils
            findutils
            gawk
            gnugrep
            gnused
            gnutar
            gzip
            inotify-tools
            libnotify
            util-linux
            xrandr
            gamemode
            mangohud
            SDL2
            libxcomposite
            libxxf86vm
            libgcrypt
          ];

        extraEnv = {
          EGL_DISABLE_SELF_UPDATE = "1";
          PROTONPATH = "GE-Proton";
          PROTON_ENABLE_WAYLAND = "1";
          PROTON_USE_NTSYNC = "1";
          AMD_VULKAN_ICD = "RADV";
        };

        runScript = "${egl-umu}/bin/egl-umu";

        privateTmp = false;
        dieWithParent = false;

        extraInstallCommands = ''
          ln -s epic-games-launcher $out/bin/egl-umu
          mkdir -p $out/share
          ln -s ${unwrapped}/share/applications $out/share
          ln -s ${unwrapped}/share/icons $out/share
        '';

        passthru = {
          inherit (prev.epic-games-launcher) src unwrapped updateScript;
          inherit egl-umu;
        };
      };
    };

  flake.modules.nixos.egl =
    { pkgs, ... }:
    {
      nixpkgs.overlays = [ config.flake.overlays.epic-games-launcher ];

      environment.systemPackages = [
        pkgs.epic-games-launcher
      ];
    };
}
