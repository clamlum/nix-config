{ config, ... }:
let
  topConfig = config;
in
{
  flake.wrappers.fuzzel =
    { wlib, ... }:
    {
      imports = [ wlib.wrapperModules.fuzzel ];

      settings = {
        main = {
          font = "JetBrainsMono Nerd Font:size=12";
          dpi-aware = "yes";
          prompt = "❯ ";
          placeholder = "Type to search…";
          show-actions = "no";
          match-mode = "fuzzy";
          terminal = "rio";
          exit-on-keyboard-focus-loss = "yes";

          width = 50;
          lines = 6;
          line-height = 24;
          horizontal-pad = 1;
          vertical-pad = 1;
          inner-pad = 2;
          anchor = "center";

          password-character = "*";
          filter-desktop = "yes";

          icon-theme = "Adwaita";
          icons-enabled = "no";

          sort-result = "yes";
          match-counter = "yes";

          render-workers = 2;
        };

        colors = {
          background = "1f2134ff";
          text = "c8c8e6ff";
          input = "c8c8e6ff";

          prompt = "4ea1ffff";
          match = "4ea1ffff";

          placeholder = "595959ff";
          selection = "44475aff";
          selection-text = "c8c8e6ff";
          selection-match = "4ea1ffff";

          border = "6c8affff";
          counter = "b4d7ffff";
        };

        border = {
          width = 2;
          radius = 0;
        };

        dmenu = {
          mode = "text";
          exit-immediately-if-empty = "no";
        };

        key-bindings = {
          execute = "Return Tab";
          execute-or-next = "none";
        };
      };
    };

  flake.modules.nixos.fuzzel =
    { config, pkgs, ... }:
    let
      fuzzelPkg = config.wrappers.fuzzel.wrapper;

      calculator-script = pkgs.writeShellApplication {
        name = "fuzzel-calc";
        runtimeInputs = [
          pkgs.bc
          fuzzelPkg
          pkgs.wl-clipboard
        ];
        text = builtins.readFile ../../scripts/fuzzel/fuzzel-calc.sh;
      };

      edit-script = pkgs.writeShellApplication {
        name = "fuzzel-edit";
        runtimeInputs = [
          pkgs.coreutils
          pkgs.findutils
          fuzzelPkg
          pkgs.gnused
        ];
        text = builtins.readFile ../../scripts/fuzzel/fuzzel-edit.sh;
      };

      clip-script = pkgs.writeShellApplication {
        name = "fuzzel-clip";
        runtimeInputs = [
          pkgs.cliphist
          pkgs.coreutils
          fuzzelPkg
          pkgs.wl-clipboard
        ];
        text = builtins.readFile ../../scripts/fuzzel/fuzzel-clip.sh;
      };

      calcDesktop = pkgs.makeDesktopItem {
        name = "fuzzel-calc";
        desktopName = "=";
        comment = "Fuzzel Calculator";
        exec = "${calculator-script}/bin/fuzzel-calc";
        terminal = false;
        categories = [ "Utility" ];
      };

      editDesktop = pkgs.makeDesktopItem {
        name = "fuzzel-edit";
        desktopName = "/";
        comment = "Fuzzel Editor";
        exec = "${edit-script}/bin/fuzzel-edit";
        terminal = false;
        categories = [ "Utility" ];
      };

      clipDesktop = pkgs.makeDesktopItem {
        name = "fuzzel-clip";
        desktopName = "Clipboard";
        comment = "Fuzzel Clipboard History";
        exec = "${clip-script}/bin/fuzzel-clip";
        terminal = false;
        categories = [ "Utility" ];
      };
    in
    {
      imports = [
        topConfig.flake.wrappers.fuzzel.install
      ];

      wrappers.fuzzel.enable = true;

      environment.systemPackages = [
        pkgs.bc
        pkgs.cliphist
        calculator-script
        edit-script
        clip-script
        calcDesktop
        editDesktop
        clipDesktop
      ];

      systemd.user.services = {
        cliphist = {
          description = "Clipboard history daemon (text)";
          wantedBy = [ "graphical-session.target" ];
          partOf = [ "graphical-session.target" ];
          after = [ "graphical-session.target" ];
          serviceConfig = {
            ExecStart = "${pkgs.wl-clipboard}/bin/wl-paste --type text --watch ${pkgs.cliphist}/bin/cliphist store";
            Restart = "on-failure";
          };
        };

        cliphist-images = {
          description = "Clipboard history daemon (images)";
          wantedBy = [ "graphical-session.target" ];
          partOf = [ "graphical-session.target" ];
          after = [ "graphical-session.target" ];
          serviceConfig = {
            ExecStart = "${pkgs.wl-clipboard}/bin/wl-paste --type image --watch ${pkgs.cliphist}/bin/cliphist store";
            Restart = "on-failure";
          };
        };
      };
    };
}
