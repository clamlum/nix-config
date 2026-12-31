{ config, ... }:
let
  inherit (config.flake.meta) username;

  colorHighlightLanguages = [
    # Upstream color-highlight languages
    "HTML"
    "JSON"
    "JSONC"
    "JSON5"
    "Tera"
    "Tera (HTML)"
    "Tera (CSS)"
    "Tera (JSON)"
    "Tera (YAML)"
    "Tera (TOML)"
    "ERB"
    "JavaScript"
    "TypeScript"
    "CSS"
    "JSX"
    "TSX"
    "Vue.js"
    "YAML"
    "TOML"
    "XML"
    "Rust"
    "Ruby"
    "Python"
    "Go"
    # Additional languages
    "Nix"
    "QML"
    "ini"
    "INI"
    "SCSS"
    "Sass"
    "Less"
    "Markdown"
    "Plain Text"
    "Shell Script"
    "Bash"
    "C"
    "C++"
    "Lua"
    "KDL"
    "Hyprlang"
    "Dockerfile"
    "Swift"
    "Kotlin"
    "Java"
    "Zig"
  ];

  mkColorHighlightExtension =
    pkgs:
    let
      upstream = pkgs.fetchurl {
        name = "color-highlight-0.2.2.tar.gz";
        url = "https://api.zed.dev/extensions/color-highlight/0.2.2/download";
        hash = "sha256-X5aWcVp5L86Osjrq58pWM8FjXOtZ0/j/76tOiQJvsl8=";
      };
      manifest = pkgs.writeText "extension.toml" ''
        id = "color-highlight"
        name = "Color Highlight"
        version = "0.2.2"
        schema_version = 1
        description = "Highlight colors in your editor based on color-lsp."
        repository = "https://github.com/huacnlee/color-lsp/tree/main/zed-color-highlight"
        authors = ["Jason Lee <huacnlee@gmail.com>"]
        themes = []
        icon_themes = []
        languages = []
        capabilities = []

        [lib]
        kind = "Rust"
        version = "0.7.0"

        [grammars]

        [language_servers.color-lsp]
        languages = ${builtins.toJSON colorHighlightLanguages}
        code_action_kinds = []

        [language_servers.color-lsp.language_ids]

        [context_servers]

        [agent_servers]

        [slash_commands]
      '';
    in
    pkgs.runCommand "zed-color-highlight-local" { } ''
      mkdir -p "$out"
      tar -xzf "${upstream}" -C "$out"
      cp "${manifest}" "$out/extension.toml"
    '';
in
{
  perSystem =
    { pkgs, ... }:
    {
      packages.zed-color-highlight = mkColorHighlightExtension pkgs;
    };

  flake.modules.homeManager.zed =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      extRelBase =
        if pkgs.stdenv.hostPlatform.isDarwin then
          "Library/Application Support/Zed/extensions"
        else
          ".local/share/zed/extensions";
      extAbsBase = "${config.home.homeDirectory}/${extRelBase}";
      colorHighlightExt = mkColorHighlightExtension pkgs;
    in
    {
      # Zed treats symlinked entries in installed/ as dev extensions (dev = true),
      # preventing the registry auto-updater from overwriting our patched manifest.
      # Remove any non-symlink marketplace copy before Home Manager creates the link.
      home.activation.removeMarketplaceColorHighlight = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
        target="${extAbsBase}/installed/color-highlight"
        if [ -d "$target" ] && [ ! -L "$target" ]; then
          run rm -rf "$target"
        fi
      '';

      home.file."${extRelBase}/installed/color-highlight" = {
        source = colorHighlightExt;
        force = true;
        onChange = ''
          rm -f "${extAbsBase}/index.json"
        '';
      };
    };

  flake.modules.generic.zed =
    { lib, pkgs, ... }:
    let
      caBundle =
        if pkgs.stdenv.hostPlatform.isDarwin then
          "/etc/ssl/cert.pem"
        else
          "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt";

      zed-wrapped = pkgs.symlinkJoin {
        name = "zed-editor-wrapped";
        paths = [ pkgs.zed-editor ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          for bin in "$out/bin/zeditor" "$out/bin/zed"; do
            if [ -e "$bin" ]; then
              wrapProgram "$bin" \
                --set SSL_CERT_FILE "${caBundle}" \
                --set REQUESTS_CA_BUNDLE "${caBundle}"
            fi
          done

          if [ -d "${pkgs.zed-editor}/share/applications" ]; then
            if [ -L "$out/share" ]; then
              rm "$out/share"
              mkdir -p "$out/share"
              for entry in "${pkgs.zed-editor}/share/"*; do
                [ -e "$entry" ] || continue
                ln -s "$entry" "$out/share/$(basename "$entry")"
              done
            fi
            rm -rf "$out/share/applications"
            mkdir -p "$out/share/applications"
            for f in "${pkgs.zed-editor}/share/applications/"*.desktop; do
              [ -e "$f" ] || continue
              install -m 644 "$f" "$out/share/applications/$(basename "$f")"
              substituteInPlace "$out/share/applications/$(basename "$f")" \
                --replace-quiet "${pkgs.zed-editor}" "$out"
            done
          fi
        '';
      };
    in
    {
      home-manager.users.${username}.imports = [
        config.flake.modules.homeManager.zed
      ];

      environment.variables = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
        SSL_CERT_FILE = caBundle;
        REQUESTS_CA_BUNDLE = caBundle;
      };

      environment.systemPackages = [
        zed-wrapped
        pkgs.color-lsp
        pkgs.nil
        pkgs.nixd
        pkgs.nixfmt
      ]
      ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
        pkgs.kdePackages.qtdeclarative
      ];
    };
}
