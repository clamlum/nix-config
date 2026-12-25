{ inputs, ... }:
let
  stablePkgs = inputs.nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ] (
    system:
    import inputs.nixpkgs-stable {
      inherit system;
      config.allowUnfree = true;
    }
  );
in
{
  flake.stablePkgs = stablePkgs;

  flake.modules.generic.pkgs-global =
    { lib, pkgs, ... }:
    {
      environment.variables.RUST_SRC_PATH = "${pkgs.rustPlatform.rustLibSrc}";

      environment.systemPackages = [
        pkgs.python3
        pkgs.rustc
        pkgs.rustPlatform.rustLibSrc
        pkgs.cargo

        pkgs.mpv
        (lib.lowPrio pkgs.ffmpeg)

        pkgs.antigravity-cli
        pkgs.antigravity-hub

        inputs.helium.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];
    };

  flake.modules.nixos.pkgs-linux =
    { pkgs, ... }:
    let
      stable = stablePkgs.${pkgs.stdenv.hostPlatform.system};
    in
    {
      environment.systemPackages = [
        pkgs.easyeffects
        pkgs.playerctl
        pkgs.picard

        pkgs.wl-clipboard
        pkgs.p7zip
        pkgs.nautilus

        pkgs.bitwarden-desktop

        pkgs.antigravity-acp
        pkgs.antigravity-ide
        pkgs.bubblewrap

        stable.libreoffice-qt
      ];
    };

  flake.modules.nixos.pkgs-nixos =
    { pkgs, ... }:
    {
      programs.localsend = {
        enable = true;
        openFirewall = true;
      };

      environment.systemPackages = [
        pkgs.gradle_9
        pkgs.jdk25
        pkgs.idea
        pkgs.ddcutil
        pkgs.openrgb
      ];
    };

  flake.modules.nixos.pkgs-laptop =
    { pkgs, ... }:
    {
      environment.systemPackages = [
        pkgs.vesktop
        (pkgs.prismlauncher.override {
          additionalLibs = [ pkgs.freetype ];
        })
      ];
    };

  flake.modules.darwin.pkgs-darwin =
    { pkgs, ... }:
    {
      environment.systemPackages = [
        pkgs.vesktop
      ];
    };
}
