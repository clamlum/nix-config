{ inputs, lib, ... }:
{
  imports = [
    inputs.flake-parts.flakeModules.modules
    inputs.nix-wrapper-modules.flakeModules.wrappers
  ];

  options.flake.meta = lib.mkOption {
    type = lib.types.attrsOf lib.types.anything;
    default = { };
    description = "Shared metadata across the flake (e.g. username).";
  };

  options.flake.stablePkgs = lib.mkOption {
    type = lib.types.attrsOf lib.types.raw;
    default = { };
    description = "Memoized per-system nixpkgs-stable instances.";
  };

  config = {
    systems = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
    flake.meta.username = "clamt";
  };
}
