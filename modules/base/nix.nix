{
  flake.modules.generic.nix-settings = {
    nix.settings = {
      auto-optimise-store = false;
      experimental-features = [
        "nix-command"
        "flakes"
        "pipe-operators"
      ];
    };

    nix.optimise.automatic = true;

    nixpkgs.config.allowUnfree = true;
  };
}
