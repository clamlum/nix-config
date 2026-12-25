{ config, ... }:
let
  inherit (config.flake.meta) username;
in
{
  flake.modules.homeManager.fuzzel =
    { pkgs, ... }:
    let
      calculator-script = pkgs.writeShellApplication {
        name = "fuzzel-calc";
        runtimeInputs = [
          pkgs.bc
          pkgs.fuzzel
          pkgs.wl-clipboard
        ];
        text = builtins.readFile ../../scripts/fuzzel/fuzzel-calc.sh;
      };
      edit-script = pkgs.writeShellApplication {
        name = "fuzzel-edit";
        runtimeInputs = [
          pkgs.coreutils
          pkgs.findutils
          pkgs.fuzzel
          pkgs.gnused
        ];
        text = builtins.readFile ../../scripts/fuzzel/fuzzel-edit.sh;
      };
    in
    {
      home.packages = [
        pkgs.fuzzel
        pkgs.bc
        calculator-script
        edit-script
      ];

      xdg.enable = true;
      xdg.desktopEntries.calc = {
        name = "=";
        comment = "Fuzzel Calculator";
        exec = "${calculator-script}/bin/fuzzel-calc";
        terminal = false;
        categories = [ "Utility" ];
      };

      xdg.desktopEntries.edit = {
        name = "/";
        comment = "Fuzzel Editor";
        exec = "${edit-script}/bin/fuzzel-edit";
        terminal = false;
        categories = [ "Utility" ];
      };

      programs.fuzzel = {
        enable = true;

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
    };

  flake.modules.nixos.fuzzel = {
    home-manager.users.${username}.imports = [
      config.flake.modules.homeManager.fuzzel
    ];
  };
}
