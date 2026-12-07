{ config, inputs, ... }:
{
  flake.overlays.ladybird = final: _prev: {
    ladybird = final.callPackage "${inputs.ladybird-pr}/pkgs/by-name/la/ladybird/package.nix" { };
  };

  flake.modules.nixos.ladybird = {
    nixpkgs.overlays = [ config.flake.overlays.ladybird ];

    programs.ladybird.enable = true;
  };
}
