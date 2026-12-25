{ inputs, ... }:

let
  rioModule = inputs.nix-wrapper-modules.lib.wrapModule (
    { config, lib, pkgs, wlib, ... }:
    let
      isDarwin = pkgs.stdenv.isDarwin;
      tomlFormat = pkgs.formats.toml { };

      configDir = pkgs.linkFarm "rio-config" [
        {
          name = "config.toml";
          path = tomlFormat.generate "config.toml" config.settings;
        }
      ];
    in
    {
      imports = [ wlib.modules.default ];

      options.settings = lib.mkOption {
        type = tomlFormat.type;
        default = { };
        description = "Rio configuration rendered to config.toml.";
      };

      config = {
        package = lib.mkDefault pkgs.rio;
        env.RIO_CONFIG_HOME = "${configDir}";

        settings = {
          confirm-before-quit = lib.mkDefault false;

          fonts = {
            family = lib.mkDefault "JetBrainsMono Nerd Font";
            size = lib.mkDefault 14;
          };

          cursor = {
            shape = lib.mkDefault "beam";
            blinking = lib.mkDefault true;
          };

          navigation = {
            mode = lib.mkDefault "Tab";
            hide-if-single = lib.mkDefault true;
          };

          window = {
            opacity = lib.mkDefault 1.0;
          } // lib.optionalAttrs isDarwin {
            width = lib.mkDefault 860;
            decorations = lib.mkDefault "transparent";
          };

          colors = {
            background = lib.mkDefault "#161828";
            foreground = lib.mkDefault "#FFFFFF";
            cursor = lib.mkDefault "#FFFFFF";

            # Tab text colors (tab backgrounds derive from colors.background)
            tabs = lib.mkDefault "#FFFFFF";
            tabs-active = lib.mkDefault "#FFFFFF";
          };
        } // lib.optionalAttrs isDarwin {
          # [top/bottom, left/right] inner panel padding
          panel.padding = lib.mkDefault [ 28 0 ];
        } // lib.optionalAttrs (!isDarwin) {
          bindings.keys = lib.mkDefault [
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
      };
    }
  );
in
{
  perSystem = { pkgs, ... }: {
    packages.rio = rioModule.wrap { inherit pkgs; };
  };

  flake.modules.generic.rio =
    { config, lib, pkgs, ... }:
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
          Host *
            SetEnv TERM=xterm-256color
        '';
      };
    };
}
