{ config, ... }:
{
  flake.overlays.ladybird = final: _prev: {
    ladybird =
      let
        rev = "8fd9be1223f832392f8b6f97bd4f49bdb2b2f24e";

        prSrc = final.fetchFromGitHub {
          name = "ladybird-pr-${rev}";
          owner = "NixOS";
          repo = "nixpkgs";
          inherit rev;
          sparseCheckout = [ "pkgs/by-name/la/ladybird" ];
          hash = "sha256-xI71hEyFB4I5FME3k8yvmlK63wyDEvNd981mpMl4c5o=";
        };
      in
      final.callPackage "${prSrc}/pkgs/by-name/la/ladybird/package.nix" { };
  };

  flake.modules.nixos.ladybird = {
    nixpkgs.overlays = [ config.flake.overlays.ladybird ];

    programs.ladybird.enable = true;
  };
}
