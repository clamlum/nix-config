{
  flake.modules.nixos.discord =
    { pkgs, ... }:
    let
      discord = pkgs.discord.override {
        withVencord = true;
        withOpenASAR = true;
      };

      discord-wrapped = pkgs.symlinkJoin {
        name = "discord-wrapped";
        paths = [ discord ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          wrapProgram $out/bin/discord --add-flags "--enable-blink-features=MiddleClickAutoscroll"
          wrapProgram $out/bin/Discord --add-flags "--enable-blink-features=MiddleClickAutoscroll"

          if [ -d "${discord}/share/applications" ]; then
            if [ -L "$out/share" ]; then
              rm "$out/share"
              mkdir -p "$out/share"
              for entry in "${discord}/share/"*; do
                [ -e "$entry" ] || continue
                ln -s "$entry" "$out/share/$(basename "$entry")"
              done
            fi
            rm -rf "$out/share/applications"
            mkdir -p "$out/share/applications"
            for f in "${discord}/share/applications/"*.desktop; do
              [ -e "$f" ] || continue
              install -m 644 "$f" "$out/share/applications/$(basename "$f")"
              substituteInPlace "$out/share/applications/$(basename "$f")" \
                --replace-quiet "${discord}" "$out"
            done
          fi
        '';
      };
    in
    {
      environment.systemPackages = [
        discord-wrapped
      ];
    };
}
