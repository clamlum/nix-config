{
  inputs = {
    self.submodules = true;

    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    nixpkgs-stable.url = "github:NixOS/nixpkgs/nixos-26.05";

    flake-parts.url = "github:hercules-ci/flake-parts";
    import-tree.url = "github:vic/import-tree";

    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-wrapper-modules = {
      url = "github:nix-community/nix-wrapper-modules";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    x1e-nixos.url = "git+https://git.scug.io/nikkuss/x1e-nixos.git";

    nixos-avf = {
      url = "github:nix-community/nixos-avf";
      inputs.nixpkgs.follows = "nixpkgs";
    };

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

    luciole = {
      url = "github:noctalia-dev/luciole";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    lanzaboote = {
      url = "github:nix-community/lanzaboote";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    eac = {
      url = "path:./eac";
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

    egl-umu = {
      url = "github:Open-Wine-Components/egl-umu";
      flake = false;
    };

    launchslop = {
      url = "github:clamlum/launchslop";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    paneru = {
      url = "github:karinushka/paneru";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        nix-darwin.follows = "nix-darwin";
        flake-parts.follows = "flake-parts";
        import-tree.follows = "import-tree";
      };
    };

    zsh-config = {
      url = "path:./zsh-config";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
        nix-wrapper-modules.follows = "nix-wrapper-modules";
      };
    };
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        (inputs.import-tree ./modules)
        inputs.zsh-config.flakeModules.default
      ];
    };

  nixConfig = {
    extra-experimental-features = [
      "nix-command"
      "flakes"
      "pipe-operators"
    ];
    extra-substituters = [
      "https://cache.clamlum.com?priority=10"
    ];
    extra-trusted-public-keys = [
      "cache.clamlum.com-1:8FNflsyvXRtarHntCPX5SGPyvXo/ESXgnauOfv0P2Pw="
    ];
  };
}
