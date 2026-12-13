{ config, ... }:
let
  topConfig = config;
in
{
  flake.wrappers.zsh =
    {
      config,
      lib,
      pkgs,
      wlib,
      ...
    }:
    let
      rawOmpConfig = builtins.readFile ../../resources/shell/.theme.omp.json;
      baseOmpConfig = builtins.fromJSON rawOmpConfig;
      basePalette = baseOmpConfig.palettes.list.${config.ompTheme} or baseOmpConfig.palettes.list.blue;
      ompThemeContent =
        if config.ompPalette == { } then
          rawOmpConfig
        else
          builtins.toJSON (
            lib.recursiveUpdate baseOmpConfig {
              palettes.list.${config.ompTheme} = basePalette // config.ompPalette;
            }
          );
    in
    {
      imports = [ wlib.wrapperModules.zsh ];

      options = {
        ompTheme = lib.mkOption {
          type = lib.types.str;
          default = "blue";
          description = "Base Oh My Posh palette name (e.g. blue, green, purple, yellow, red, jellyfin).";
        };

        ompPalette = lib.mkOption {
          type = lib.types.attrsOf lib.types.str;
          default = { };
          description = "Color overrides merged into the active base Oh My Posh palette.";
        };
      };

      config = {
        hmSessionVariables = null;

        env = {
          ZSH = "${pkgs.oh-my-zsh}/share/oh-my-zsh";
          RUST_SRC_PATH = "${pkgs.rustPlatform.rustLibSrc}";
          OMP_THEME = config.ompTheme;
        };

        runtimePkgs = [
          pkgs.lsd
          pkgs.bat
          pkgs.zoxide
          pkgs.file
          pkgs.nh
          pkgs.rom
          pkgs.oh-my-posh
        ];

        constructFiles.ompTheme = {
          relPath = "themes/theme.omp.json";
          content = lib.mkDefault ompThemeContent;
        };

        zshrc.content = ''
          export ZSH_CACHE_DIR="''${XDG_CACHE_HOME:-$HOME/.cache}/oh-my-zsh"
          export ZSH_COMPDUMP="$ZSH_CACHE_DIR/.zcompdump-''${HOST}-''${ZSH_VERSION}"

          source ${pkgs.zsh-autosuggestions}/share/zsh-autosuggestions/zsh-autosuggestions.zsh
          source ${pkgs.zsh-syntax-highlighting}/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
          source ${pkgs.zsh-you-should-use}/share/zsh/plugins/you-should-use/you-should-use.plugin.zsh
          source ${pkgs.zsh-nix-shell}/share/zsh-nix-shell/nix-shell.plugin.zsh

          plugins=(git)
          source $ZSH/oh-my-zsh.sh

          alias ls="lsd --group-directories-first -A"
          alias cat="bat -p"
          alias cd="z"
          alias zed="zeditor"

          REBUILD_SCRIPT="~/nix-config/scripts/rebuild.sh"

          alias nrs="sh $REBUILD_SCRIPT -a switch"
          alias nrt="sh $REBUILD_SCRIPT -a test"
          alias nrbu="sh $REBUILD_SCRIPT -a build"
          alias nrbo="sh $REBUILD_SCRIPT -a boot"
          alias ncg="nh clean all -q"

          i () {
            if [[ $# -eq 0 ]]; then
              nix-shell
            else
              nix-shell -p "$@"
            fi
          }

          function sshkey() {
              if [[ -n $SSH_CONNECTION ]]; then
                  echo "Not running copy command over SSH."
                  cat ~/.ssh/id_ed25519.pub
              elif command -v pbcopy >/dev/null 2>&1; then
                  cat ~/.ssh/id_ed25519.pub | pbcopy
                  echo "Public key copied to clipboard."
              else
                  cat ~/.ssh/id_ed25519.pub | wl-copy
                  echo "Public key copied to clipboard."
              fi
          }

          function reencode() {
              local input="$1"
              local output="''${input:r}.mp4"

              ffmpeg -i "$input" \
                  -vf scale=1920:1080 \
                  -c:v libsvtav1 -crf 28 -preset 6 \
                  -c:a aac -b:a 128k \
                  "$output"
          }

          eval "$(zoxide init zsh)"

          eval "$(oh-my-posh init zsh --config ${config.constructFiles.ompTheme.path})"

          _prompt_newline() {
            if [[ -z $_PROMPT_FIRST ]]; then
              _PROMPT_FIRST=1
            else
              print ""
            fi
          }
          precmd_functions+=(_prompt_newline)
        '';
      };
    };

  flake.modules.generic.zsh =
    {
      config,
      lib,
      options,
      pkgs,
      _class,
      ...
    }:
    let
      hasZshPackageOption = _class == "nixos" && (options.programs.zsh ? package);
    in
    {
      imports = [
        topConfig.flake.wrappers.zsh.install
      ];

      config = lib.mkMerge [
        {
          wrappers.zsh = {
            enable = true;
          }
          // lib.optionalAttrs (_class == "nixos") {
            asSystemDefault = true;
          };

          environment.systemPackages = [
            pkgs.lsd
            pkgs.bat
            pkgs.zoxide
            pkgs.file
            pkgs.nh
            pkgs.tmux
            pkgs.oh-my-posh
          ];
        }
        (lib.optionalAttrs (_class == "nixos") {
          programs.zsh = {
            enableGlobalCompInit = false;
          }
          // lib.optionalAttrs hasZshPackageOption {
            package = config.wrappers.zsh.wrapper;
          };
        })
        (lib.mkIf (_class == "nixos" && !hasZshPackageOption) {
          environment.systemPackages = [
            (lib.hiPrio config.wrappers.zsh.wrapper)
          ];
          environment.shells = [
            "${config.wrappers.zsh.wrapper}/bin/zsh"
          ];
        })
        (lib.optionalAttrs (_class == "darwin") {
          programs.zsh.enable = true;
          programs.zsh.enableGlobalCompInit = false;
          programs.zsh.promptInit = "";
          environment.systemPackages = [
            (lib.hiPrio config.wrappers.zsh.wrapper)
          ];
          environment.shells = [
            config.wrappers.zsh.wrapper
          ];
        })
      ];
    };
}
