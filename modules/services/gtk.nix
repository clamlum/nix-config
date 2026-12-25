{
  flake.modules.nixos.gtk =
    { pkgs, ... }:
    {
      programs.dconf.enable = true;

      environment.systemPackages = [
        pkgs.glib
        pkgs.gsettings-desktop-schemas
      ];
    };
}
