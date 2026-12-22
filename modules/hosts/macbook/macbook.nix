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
        generic.wezterm
        generic.rio
        generic.kopuz
        darwin.launchslop

        # Desktop
        darwin.paneru

        # Shell
        generic.zsh
        generic.git
        generic.nix-shell

        # Services
        darwin.wireguard
      ];

      nixpkgs.hostPlatform = "aarch64-darwin";

      networking.hostName = "macbook";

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

      # Allow unsigned and ad-hoc signed nixpkgs binaries and GUI apps to access
      # local network resources without triggering Local Network Privacy blocks.
      system.defaults.CustomSystemPreferences."com.apple.network.local-network" =
        let
          localRanges = [
            "10.0.0.0/8"
            "172.16.0.0/12"
            "192.168.0.0/16"
            "169.254.0.0/16"
            "fc00::/7"
            "fe80::/10"
          ];
        in
        {
          AllowedEthernetLocalNetworkAddresses = localRanges;
          AllowedWiFiLocalNetworkAddresses = localRanges;
        };

      nix.settings = {
        trusted-users = [
          "root"
          username
          "@admin"
        ];
        extra-substituters = [ "https://cache.clamlum.com" ];
        extra-trusted-public-keys = [
          "cache.clamlum.com-1:8FNflsyvXRtarHntCPX5SGPyvXo/ESXgnauOfv0P2Pw="
        ];
      };

      users.knownUsers = [ username ];
      users.users.${username} = {
        uid = 501;
        shell = config.wrappers.zsh.wrapper;
      };

      fonts.packages = [
        pkgs.nerd-fonts.jetbrains-mono
      ];
    };

  flake.darwinConfigurations.macbook = inputs.nix-darwin.lib.darwinSystem {
    modules = [ darwin.macbook ];
  };
}
