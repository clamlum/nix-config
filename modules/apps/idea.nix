{ config, ... }:
{
  flake.overlays.idea =
    _self: super:
    let
      idea-pkg = super.intellij-idea;
      libs = with super; [
        mesa
        libGL
        libGLU
        libglvnd
        glfw
        libx11
        libxext
        libxrandr
        libxcursor
        libxi
        libxxf86vm
        openal
        alsa-lib
        libpulseaudio
      ];
    in
    {
      idea = super.symlinkJoin {
        name = "idea-with-gl";
        paths = [ idea-pkg ];
        nativeBuildInputs = [ super.makeWrapper ];
        postBuild = ''
          wrapProgram $out/bin/intellij-idea \
            --prefix LD_LIBRARY_PATH : ${super.lib.makeLibraryPath libs}

          if [ -d "${idea-pkg}/share/applications" ]; then
            if [ -L "$out/share" ]; then
              rm "$out/share"
              mkdir -p "$out/share"
              for entry in "${idea-pkg}/share/"*; do
                [ -e "$entry" ] || continue
                ln -s "$entry" "$out/share/$(basename "$entry")"
              done
            fi
            rm -rf "$out/share/applications"
            mkdir -p "$out/share/applications"
            for f in "${idea-pkg}/share/applications/"*.desktop; do
              [ -e "$f" ] || continue
              install -m 644 "$f" "$out/share/applications/$(basename "$f")"
              substituteInPlace "$out/share/applications/$(basename "$f")" \
                --replace-quiet "${idea-pkg}" "$out"
            done
          fi
        '';
      };
    };

  flake.modules.nixos.pkgs-nixos = {
    nixpkgs.overlays = [ config.flake.overlays.idea ];
  };
}
