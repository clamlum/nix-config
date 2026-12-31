{ inputs, ... }:
{
  flake.modules.generic.kopuz =
    { lib, pkgs, ... }:
    let
      darwinManifest = builtins.fromJSON (
        builtins.readFile ../../resources/manifests/kopuz-releases.json
      );

      kopuzDarwin = pkgs.stdenvNoCC.mkDerivation {
        pname = "kopuz-nightly";
        inherit (darwinManifest) version;

        src = pkgs.fetchurl {
          inherit (darwinManifest) url sha256;
        };

        nativeBuildInputs = [ pkgs._7zz ];

        sourceRoot = ".";

        unpackPhase = ''
          runHook preUnpack
          7zz x "$src" -y
          runHook postUnpack
        '';

        installPhase = ''
          runHook preInstall
          mkdir -p "$out/Applications" "$out/bin"
          app="$(find . -maxdepth 3 -name '*.app' -type d | head -n 1)"
          if [ -z "$app" ]; then
            echo "kopuz: no .app bundle found inside DMG" >&2
            exit 1
          fi
          cp -R "$app" "$out/Applications/"
          appName="$(basename "$app")"
          for bin in "$out/Applications/$appName/Contents/MacOS/"*; do
            if [ -x "$bin" ] && [ -f "$bin" ]; then
              ln -s "$bin" "$out/bin/$(basename "$bin")"
            fi
          done
          runHook postInstall
        '';
      };
    in
    {
      nix.settings = lib.mkIf (!pkgs.stdenv.hostPlatform.isDarwin) {
        extra-substituters = [ "https://kopuz.cachix.org" ];
        extra-trusted-public-keys = [ "kopuz.cachix.org-1:J2X3AnAYhKTJW5S3aCLoA1ckonQXVNZMQvhZA0YAufw=" ];
      };

      environment.systemPackages = [
        (
          if pkgs.stdenv.hostPlatform.isDarwin then
            kopuzDarwin
          else
            inputs.kopuz.packages.${pkgs.stdenv.hostPlatform.system}.default
        )
      ];
    };
}
