{ config, inputs, ... }:
let
  inherit (config.flake.meta) username;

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
    let
      isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
      tomlFormat = pkgs.formats.toml { };
      rioConfigFile = tomlFormat.generate "config.toml" (
        lib.recursiveUpdate (mkRioDefaults { inherit lib isDarwin; }) config.rio.settings
      );
    in
    {
      options.rio.settings = lib.mkOption {
        type = tomlFormat.type;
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

        # macOS GUI launches of Rio.app bypass $out/bin wrapper env vars, so also
        # place config.toml at Rio's default ~/.config/rio/config.toml path.
        home-manager.users.${username}.home.file.".config/rio/config.toml" = lib.mkIf isDarwin {
          source = rioConfigFile;
        };

        programs.ssh.extraConfig = lib.mkAfter ''
          Match exec "case \"$TERM\" in rio|rio-*|xterm-rio) true ;; *) false ;; esac"
            SetEnv TERM=xterm-256color
        '';
      };
    };
}
