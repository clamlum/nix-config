{ config, ... }:
let
  inherit (config.flake.meta) username;

  qtThemeDir = ../../resources/qt;
  midnightColors = builtins.readFile (qtThemeDir + "/Midnight.colors");
in
{
  flake.modules.homeManager.qt =
    { config, ... }:
    let
      cfgHome = config.xdg.configHome;

      mkQtctConfig =
        {
          colorSchemePath,
          fontGeneral,
          fontFixed,
        }:
        ''
          [Appearance]
          color_scheme_path=${colorSchemePath}
          custom_palette=true
          icon_theme=breeze-dark
          standard_dialogs=default
          style=kvantum

          [Fonts]
          fixed="${fontFixed}"
          general="${fontGeneral}"

          [Interface]
          activate_item_on_single_click=1
          buttonbox_layout=0
          cursor_flash_time=1000
          dialog_buttons_have_icons=1
          double_click_interval=400
          gui_effects=@Invalid()
          keyboard_scheme=2
          menus_have_icons=true
          show_shortcuts_in_context_menus=true
          stylesheets=@Invalid()
          toolbutton_style=4
          underline_shortcut=1
          wheel_scroll_lines=3

          [Troubleshooting]
          force_raster_widgets=1
          ignored_applications=@Invalid()
        '';
    in
    {
      xdg.configFile = {
        "Kvantum/kvantum.kvconfig" = {
          text = ''
            [General]
            theme=Midnight
          '';
          force = true;
        };

        "Kvantum/Midnight" = {
          source = qtThemeDir + "/Midnight";
          recursive = true;
          force = true;
        };

        "qt5ct/colors/Midnight.conf" = {
          source = qtThemeDir + "/Midnight.conf";
          force = true;
        };

        "qt6ct/colors/Midnight.conf" = {
          source = qtThemeDir + "/Midnight.conf";
          force = true;
        };

        "qt5ct/qt5ct.conf" = {
          text = mkQtctConfig {
            colorSchemePath = "${cfgHome}/qt5ct/colors/Midnight.conf";
            fontGeneral = "Noto Sans CJK SC,11,-1,5,50,0,0,0,0,0";
            fontFixed = "JetBrainsMono Nerd Font,11,-1,5,50,0,0,0,0,0";
          };
          force = true;
        };

        "qt6ct/qt6ct.conf" = {
          text = mkQtctConfig {
            colorSchemePath = "${cfgHome}/qt6ct/colors/Midnight.conf";
            fontGeneral = "Noto Sans CJK SC,11,-1,5,400,0,0,0,0,0,0,0,0,0,0,1";
            fontFixed = "JetBrainsMono Nerd Font,11,-1,5,400,0,0,0,0,0,0,0,0,0,0,1";
          };
          force = true;
        };

        "kdeglobals" = {
          text = ''
            ${midnightColors}
            [Icons]
            Theme=breeze-dark

            [KDE]
            widgetStyle=kvantum
          '';
          force = true;
        };
      };

      xdg.dataFile."color-schemes/Midnight.colors" = {
        source = qtThemeDir + "/Midnight.colors";
        force = true;
      };
    };

  flake.modules.nixos.qt =
    { pkgs, ... }:
    {
      qt = {
        enable = true;
        platformTheme = "qt5ct";
      };

      environment.systemPackages = [
        pkgs.libsForQt5.qtstyleplugin-kvantum
        pkgs.qt6Packages.qtstyleplugin-kvantum
        pkgs.libsForQt5.qtsvg
        pkgs.qt6.qtsvg
        pkgs.kdePackages.breeze-icons
      ];

      home-manager.users.${username}.imports = [
        config.flake.modules.homeManager.qt
      ];
    };
}
