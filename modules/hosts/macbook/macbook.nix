{ inputs, config, ... }:
let
  inherit (config.flake.meta) username;
  inherit (config.flake.modules) generic darwin;
in
{
  flake.modules.darwin.macbook =
    { config, pkgs, ... }:
    {
      imports = [
        inputs.home-manager.darwinModules.home-manager

        # Base
        generic.nix-settings
        generic.pkgs-global
        darwin.pkgs-darwin
        darwin.home

        # Apps & Terminals
        generic.zed
        generic.rio
        generic.kopuz
        darwin.launchslop

        # Desktop
        darwin.paneru

        # Shell
        generic.zsh
        generic.git

        # Services
        generic.fonts
        darwin.wireguard
      ];

      nixpkgs.hostPlatform = "aarch64-darwin";

      networking.hostName = "macbook";

      networking.applicationFirewall = {
        enable = true;
        enableStealthMode = true;
        allowSigned = true;
        allowSignedApp = true;
      };

      system.primaryUser = username;
      system.stateVersion = 6;

      security.pam.services.sudo_local = {
        touchIdAuth = true;
        reattach = true;
      };

      system.keyboard = {
        enableKeyMapping = true;
        # Remap Caps Lock (0x700000039) -> F18 (0x70000006D) so it doesn't
        # toggle caps lock but stays bindable in apps (unlike No Action).
        userKeyMapping = [
          {
            HIDKeyboardModifierMappingSrc = 30064771129;
            HIDKeyboardModifierMappingDst = 30064771181;
          }
        ];
      };

      system.defaults = {
        dock = {
          autohide = true;
          mru-spaces = false;
        };
        finder = {
          AppleShowAllExtensions = true;
          AppleShowAllFiles = true;
        };
        NSGlobalDomain = {
          ApplePressAndHoldEnabled = false;
          NSWindowShouldDragOnGesture = true;
        };
        # Allow unsigned and ad-hoc signed nixpkgs binaries and GUI apps to access
        # local LAN resources without triggering Local Network Privacy blocks.
        CustomSystemPreferences."com.apple.network.local-network" =
          let
            localRanges = [
              "192.168.2.0/24"
            ];
          in
          {
            AllowedEthernetLocalNetworkAddresses = localRanges;
            AllowedWiFiLocalNetworkAddresses = localRanges;
          };
      };

      environment.variables.NH_DARWIN_FLAKE = "/Users/${username}/nix-config?submodules=1";

      nix = {
        daemonIOLowPriority = true;
        daemonProcessType = "Background";
        gc = {
          automatic = true;
          interval = {
            Weekday = 0;
            Hour = 3;
            Minute = 0;
          };
          options = "--delete-older-than 7d";
        };
        settings = {
          trusted-users = [ "root" ];
          min-free = 1073741824;
          max-free = 5368709120;
          extra-substituters = [ "https://cache.clamlum.com?priority=10" ];
          extra-trusted-public-keys = [
            "cache.clamlum.com-1:8FNflsyvXRtarHntCPX5SGPyvXo/ESXgnauOfv0P2Pw="
          ];
        };
      };

      # Keep at most 2 system generations on macbook to stay lean.
      system.activationScripts.postActivation.text = ''
        ${config.nix.package}/bin/nix-env --profile /nix/var/nix/profiles/system --delete-generations +2 || true
      '';

      users.knownUsers = [ username ];
      users.users.${username} = {
        uid = 501;
        shell = config.wrappers.zsh.wrapper;
      };
    };

  flake.darwinConfigurations.macbook = inputs.nix-darwin.lib.darwinSystem {
    modules = [ darwin.macbook ];
  };
}
