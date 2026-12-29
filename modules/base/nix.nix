{
  flake.modules.generic.nix-settings = {
    nix.settings = {
      auto-optimise-store = false;
      warn-dirty = false;
      experimental-features = [
        "nix-command"
        "flakes"
        "pipe-operators"
      ];
      extra-substituters = [ "https://cache.clamlum.com?priority=10" ];
      extra-trusted-public-keys = [
        "cache.clamlum.com-1:8FNflsyvXRtarHntCPX5SGPyvXo/ESXgnauOfv0P2Pw="
      ];
    };

    nix.optimise.automatic = true;

    nixpkgs.config.allowUnfree = true;
  };
}
