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

      ompThemeFile = pkgs.writeText "theme.omp.json" ompThemeContent;

      precompiledZsh = pkgs.runCommand "zsh-precompiled" { } ''
        mkdir -p "$out"
        export HOME="$TMPDIR"

        ${pkgs.zoxide}/bin/zoxide init zsh > "$out/zoxide-init.zsh"

        omp_secondary="$(${pkgs.oh-my-posh}/bin/oh-my-posh print secondary --shell=zsh --eval --config ${ompThemeFile})"
        ${pkgs.oh-my-posh}/bin/oh-my-posh init zsh --config ${ompThemeFile} --print \
          | tail -n +2 \
          | ${pkgs.gawk}/bin/awk -v repl="$omp_secondary" '
              $0 == "eval \"$($_omp_executable print secondary --shell=zsh --eval)\"" {
                print repl
                next
              }
              { print }
            ' > "$out/omp-init.zsh"

        # Patch out 5 tput subprocess forks at startup in zsh-you-should-use
        ${pkgs.gawk}/bin/awk '
          /^if ! type ".*tput"/ { skip = 1; next }
          skip && /^fi$/ {
            print "NONE=$\047\\e[0m\047"
            print "BOLD=$\047\\e[1m\047"
            print "RED=$\047\\e[31m\047"
            print "YELLOW=$\047\\e[33m\047"
            print "PURPLE=$\047\\e[35m\047"
            skip = 0
            next
          }
          !skip { print }
        ' ${pkgs.zsh-you-should-use}/share/zsh/plugins/you-should-use/you-should-use.plugin.zsh \
          > "$out/you-should-use.plugin.zsh"

        # Patch out git version subprocess fork in oh-my-zsh git plugin
        ${pkgs.gawk}/bin/awk -v git_ver="${pkgs.git.version}" '
          /^# Git version checking/ {
            print "autoload -Uz is-at-least"
            print "git_version=\"" git_ver "\""
            skip = 1
            next
          }
          skip && /^\} \|\| git_version=/ { skip = 0; next }
          !skip { print }
        ' ${pkgs.oh-my-zsh}/share/oh-my-zsh/plugins/git/git.plugin.zsh \
          > "$out/git.plugin.zsh"

        cp ${pkgs.zsh-autosuggestions}/share/zsh-autosuggestions/zsh-autosuggestions.zsh "$out/zsh-autosuggestions.zsh"
        cp ${pkgs.zsh-defer}/share/zsh-defer/zsh-defer.plugin.zsh "$out/zsh-defer.plugin.zsh"

        ${pkgs.zsh}/bin/zsh -f -c '
          for f in '"$out"'/*.zsh; do
            zcompile "$f"
          done
        '
      '';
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
          RUST_SRC_PATH = "${pkgs.rustPlatform.rustLibSrc}";
          OMP_THEME = config.ompTheme;
          NOSYSZSHRC = "1";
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

        zshrc.content = lib.mkMerge [
          ''
            zmodload zsh/datetime

            # History
            HISTFILE="$HOME/.zsh_history"
            HISTSIZE=10000
            SAVEHIST=10000
            setopt HIST_IGNORE_DUPS HIST_IGNORE_SPACE HIST_VERIFY SHARE_HISTORY HIST_FCNTL_LOCK

            # Navigation & shell options
            setopt AUTO_CD AUTO_PUSHD PUSHD_IGNORE_DUPS PUSHD_MINUS INTERACTIVE_COMMENTS PROMPT_SP

            # Keybindings (replaces /etc/zinputrc & oh-my-zsh key-bindings)
            bindkey -e
            autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
            zle -N up-line-or-beginning-search
            zle -N down-line-or-beginning-search
            [[ -n "''${terminfo[kcuu1]}" ]] && bindkey "''${terminfo[kcuu1]}" up-line-or-beginning-search
            [[ -n "''${terminfo[kcud1]}" ]] && bindkey "''${terminfo[kcud1]}" down-line-or-beginning-search
            [[ -n "''${terminfo[khome]}" ]] && bindkey "''${terminfo[khome]}" beginning-of-line
            [[ -n "''${terminfo[kend]}"  ]] && bindkey "''${terminfo[kend]}"  end-of-line
            [[ -n "''${terminfo[kich1]}" ]] && bindkey "''${terminfo[kich1]}" overwrite-mode
            [[ -n "''${terminfo[kdch1]}" ]] && bindkey "''${terminfo[kdch1]}" delete-char
            [[ -n "''${terminfo[kpp]}"   ]] && bindkey "''${terminfo[kpp]}"   beginning-of-buffer-or-history
            [[ -n "''${terminfo[knp]}"   ]] && bindkey "''${terminfo[knp]}"   end-of-buffer-or-history
            [[ -n "''${terminfo[kcbt]}"  ]] && bindkey "''${terminfo[kcbt]}"  reverse-menu-complete
            bindkey '^[[A' up-line-or-beginning-search
            bindkey '^[OA' up-line-or-beginning-search
            bindkey '^[[B' down-line-or-beginning-search
            bindkey '^[OB' down-line-or-beginning-search
            bindkey '^[[H' beginning-of-line
            bindkey '^[[F' end-of-line
            bindkey '^[[3~' delete-char
            bindkey '^[[1;5C' forward-word
            bindkey '^[[1;5D' backward-word

            # Deferred compinit (skips compaudit; rebuilds only when fpath changes or dump is missing)
            export ZSH_CACHE_DIR="''${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
            [[ -d "$ZSH_CACHE_DIR" ]] || mkdir -p "$ZSH_CACHE_DIR"
            export ZSH_COMPDUMP="$ZSH_CACHE_DIR/.zcompdump-''${HOST}-''${ZSH_VERSION}"

            typeset -ga _deferred_compdefs=()
            compdef() { _deferred_compdefs+=("''${(j: :)''${(@q)@}}"); }

            _init_compinit() {
              unfunction compdef 2>/dev/null
              local _zcomp_fpath_file="$ZSH_COMPDUMP.fpath"

              autoload -Uz compinit
              if [[ -r "$ZSH_COMPDUMP" && -r "$_zcomp_fpath_file" && "$(<"$_zcomp_fpath_file")" == "$fpath" ]]; then
                compinit -C -d "$ZSH_COMPDUMP"
              else
                compinit -u -d "$ZSH_COMPDUMP"
                print -r -- "$fpath" >| "$_zcomp_fpath_file"
                { zcompile "$ZSH_COMPDUMP" } &!
              fi

              zstyle ':completion:*' menu select
              zstyle ':completion:*' matcher-list 'm:{[:lower:][:upper:]}={[:upper:][:lower:]}' 'r:|=*' 'l:|=* r:|=*'
              zstyle ':completion:*' use-cache on
              zstyle ':completion:*' cache-path "$ZSH_CACHE_DIR"

              local _cd
              for _cd in "''${_deferred_compdefs[@]}"; do
                eval "compdef $_cd"
              done
              unset _deferred_compdefs
              unfunction _init_compinit
            }

            source ${precompiledZsh}/zsh-defer.plugin.zsh

            # Helper required by oh-my-zsh git plugin
            function git_current_branch() {
              local ref
              ref=$(command git symbolic-ref --quiet HEAD 2>/dev/null)
              local ret=$?
              if [[ $ret != 0 ]]; then
                [[ $ret == 128 ]] && return
                ref=$(command git rev-parse --short HEAD 2>/dev/null) || return
              fi
              echo ''${ref#refs/heads/}
            }

            source ${precompiledZsh}/git.plugin.zsh
            source ${pkgs.zsh-nix-shell}/share/zsh-nix-shell/nix-shell.plugin.zsh

            zsh-defer _init_compinit
            zsh-defer source ${precompiledZsh}/zsh-autosuggestions.zsh
            zsh-defer source ${precompiledZsh}/you-should-use.plugin.zsh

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

            source ${precompiledZsh}/zoxide-init.zsh

            export POSH_SESSION_ID="''${EPOCHREALTIME}-$$"
            export POSH_CONFIG="${config.constructFiles.ompTheme.path}"
            source ${precompiledZsh}/omp-init.zsh

            _prompt_newline() {
              if [[ -z $_PROMPT_FIRST ]]; then
                _PROMPT_FIRST=1
              else
                print ""
              fi
            }
            precmd_functions+=(_prompt_newline)
          ''
          (lib.mkAfter ''
            zsh-defer source ${pkgs.zsh-syntax-highlighting}/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
          '')
        ];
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
            enableBashCompletion = false;
            promptInit = "";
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
          programs.zsh.enableBashCompletion = false;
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
