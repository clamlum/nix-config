{ inputs, ... }:
let
  mkRioDefaults =
    { lib, isDarwin }:
    {
      confirm-before-quit = false;

      fonts = {
        family = "JetBrainsMono Nerd Font";
        size = 14;
      };

      cursor = {
        shape = "beam";
        blinking = true;
      };

      navigation = {
        mode = "Tab";
        hide-if-single = true;
      };

      window = {
        opacity = 1.0;
      }
      // lib.optionalAttrs isDarwin {
        width = 860;
        decorations = "transparent";
      };

      colors = {
        background = "#161828";
        foreground = "#FFFFFF";
        cursor = "#FFFFFF";

        # Tab text colors (tab backgrounds derive from colors.background)
        tabs = "#FFFFFF";
        tabs-active = "#FFFFFF";
      };
    }
    // lib.optionalAttrs isDarwin {
      # [top/bottom, left/right] inner panel padding
      panel.padding = [
        28
        0
      ];
    }
    // lib.optionalAttrs (!isDarwin) {
      bindings.keys = [
        {
          key = "insert";
          "with" = "control";
          action = "Copy";
        }
        {
          key = "insert";
          "with" = "shift";
          action = "Paste";
        }
      ];
    };

  rioModule = inputs.nix-wrapper-modules.lib.wrapModule (
    {
      config,
      lib,
      pkgs,
      wlib,
      ...
    }:
    let
      isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
      tomlFormat = pkgs.formats.toml { };

      configDir = pkgs.linkFarm "rio-config" [
        {
          name = "config.toml";
          path = tomlFormat.generate "config.toml" config.settings;
        }
      ];

      # Replace the shell wrapper inside Rio.app/Contents/MacOS/rio with a native
      # arm64 Mach-O binary so Spotlight populates kMDItemExecutableArchitectures
      # and GUI launches receive RIO_CONFIG_HOME directly.
      rioPkg =
        if isDarwin then
          pkgs.symlinkJoin {
            name = "rio-${pkgs.rio.version}-darwin";
            paths = [ pkgs.rio ];
            nativeBuildInputs = [ pkgs.makeBinaryWrapper ];
            postBuild = ''
              rm -rf "$out/Applications"
              mkdir -p "$out/Applications"
              cp -rL "${pkgs.rio}/Applications/Rio.app" "$out/Applications/Rio.app"
              chmod -R u+w "$out/Applications/Rio.app"
              rm -f "$out/Applications/Rio.app/Contents/MacOS/rio"

              makeBinaryWrapper "${pkgs.rio}/bin/rio" "$out/Applications/Rio.app/Contents/MacOS/rio" \
                --inherit-argv0 \
                --set RIO_CONFIG_HOME "${configDir}"
            '';
            meta = pkgs.rio.meta;
            passthru = pkgs.rio.passthru or { };
          }
        else
          pkgs.rio;
    in
    {
      imports = [ wlib.modules.default ];

      options.settings = lib.mkOption {
        type = tomlFormat.type;
        default = { };
        description = "Rio configuration rendered to config.toml.";
      };

      config = {
        package = lib.mkDefault rioPkg;
        env.RIO_CONFIG_HOME = "${configDir}";
        settings = lib.mapAttrsRecursive (_: lib.mkDefault) (mkRioDefaults {
          inherit lib isDarwin;
        });
      };
    }
  );
in
{
  perSystem =
    { pkgs, ... }:
    {
      packages.rio = rioModule.wrap { inherit pkgs; };
    };

  flake.modules.generic.rio =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      options.rio.settings = lib.mkOption {
        type = (pkgs.formats.toml { }).type;
        default = { };
        description = "Host-specific Rio configuration overrides merged into config.toml.";
      };

      config = {
        environment.systemPackages = [
          (rioModule.wrap {
            inherit pkgs;
            settings = config.rio.settings;
          })
        ];

        programs.ssh.extraConfig = lib.mkAfter ''
          Match exec "case \"$TERM\" in rio|rio-*|xterm-rio) true ;; *) false ;; esac"
            SetEnv TERM=xterm-256color
        '';
      };
    };
}
