{ inputs, ... }:
{
  flake.modules.generic.kopuz =
    { lib, pkgs, ... }:
    let
      releases = builtins.fromJSON (builtins.readFile inputs.kopuz-releases);
      isNightlyDmg =
        asset: lib.hasPrefix "Kopuz-Nightly_" asset.name && lib.hasSuffix "_aarch64.dmg" asset.name;
      nightlyRelease =
        lib.findFirst (release: builtins.any isNightlyDmg release.assets)
          (throw "kopuz: no nightly aarch64 DMG found in kopuz-releases")
          releases;
      nightlyAsset = lib.findFirst isNightlyDmg (throw "kopuz: missing nightly DMG asset") nightlyRelease.assets;

      kopuzDarwin = pkgs.stdenvNoCC.mkDerivation {
        pname = "kopuz-nightly";
        version = lib.removePrefix "v" nightlyRelease.tag_name;

        src = pkgs.fetchurl {
          url = nightlyAsset.browser_download_url;
          sha256 = lib.removePrefix "sha256:" nightlyAsset.digest;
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
      nix.settings = {
        substituters = [ "https://kopuz.cachix.org" ];
        trusted-public-keys = [ "kopuz.cachix.org-1:J2X3AnAYhKTJW5S3aCLoA1ckonQXVNZMQvhZA0YAufw=" ];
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
