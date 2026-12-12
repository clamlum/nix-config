{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    nixpkgs-stable.url = "github:NixOS/nixpkgs/nixos-26.05";

    flake-parts.url = "github:hercules-ci/flake-parts";
    import-tree.url = "github:vic/import-tree";

    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-wrapper-modules = {
      url = "github:nix-community/nix-wrapper-modules";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    apple-silicon-support = {
      url = "github:nix-community/nixos-apple-silicon";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    asahi-firmware = {
      url = "path:/etc/nixos-firmware";
      flake = false;
    };

    not-quite-tiny-dfr.url = "git+ssh://git@github.com/clamlum/not-quite-tiny-dfr.git";

    x1e-nixos.url = "git+https://git.scug.io/nikkuss/x1e-nixos.git";

    custom-pkgs = {
      url = "git+https://git.scug.io/nikkuss/pkgs.git?rev=16337d91437112608a4ac8c079f1539d58a86d51";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    kopuz = {
      url = "git+https://github.com/kopuz-org/kopuz?submodules=1";
    };

    helium = {
      url = "github:clamlum/helium-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    luciole.url = "github:noctalia-dev/luciole";

    nixos-cachyos-eac = {
      url = "git+ssh://git@github.com/clamlum/nixos-cachyos-eac.git";
    };

    mangowm = {
      url = "github:mangowm/mango/wl-only";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    openmouse-bridge = {
      url = "github:OpenMouse-Project/OpenMouse-Bridge";
      flake = false;
    };

    ladybird-pr = {
      url = "github:NixOS/nixpkgs/pull/584562/head";
      flake = false;
    };

    discord-phoenix-patcher = {
      url = "github:Vendicated/DiscordPhoenixPatcher";
      flake = false;
    };

    discord-phoenix-manifest-x64 = {
      url = "file+https://updates.discord.com/distributions/phoenix/manifests/latest?platform=linux&arch=x64&channel=development";
      flake = false;
    };

    discord-phoenix-manifest-arm64 = {
      url = "file+https://updates.discord.com/distributions/phoenix/manifests/latest?platform=linux&arch=arm64&channel=development";
      flake = false;
    };

    egl-umu = {
      url = "github:Open-Wine-Components/egl-umu";
      flake = false;
    };
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } (
      inputs.import-tree ./modules
    );

  nixConfig = {
    experimentalFeatures = [
      "nix-command"
      "flakes"
      "pipe-operators"
      "auto-optimise-store"
    ];
    extra-substituters = [
      "https://cache.clamlum.com"
    ];
    extra-trusted-public-keys = [
      "cache.clamlum.com-1:8FNflsyvXRtarHntCPX5SGPyvXo/ESXgnauOfv0P2Pw="
    ];
  };
}
