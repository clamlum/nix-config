{ config, ... }:
let
  inherit (config.flake.meta) username;
in
{
  flake.modules.homeManager.base =
    { pkgs, lib, ... }:
    {
      home.username = username;
      home.homeDirectory = lib.mkDefault (
        if pkgs.stdenv.hostPlatform.isDarwin then "/Users/${username}" else "/home/${username}"
      );
      home.stateVersion = "25.11";

      home.file.".config/nix/nix.conf".text = ''
        experimental-features = nix-command flakes
      '';

      home.file.".config/nixpkgs/config.nix".text = ''
        {
          allowUnfree = true;
        }
      '';

      home.file.".gemini/antigravity-acp/settings.json" = {
        text = builtins.toJSON {
          auth.type = "oauth-personal";
        };
        force = true;
      };
    };

  flake.modules.nixos.home = {
    home-manager.users.${username}.imports = [
      config.flake.modules.homeManager.base
    ];
  };

  flake.modules.darwin.home = {
    users.users.${username} = {
      name = username;
      home = "/Users/${username}";
    };

    home-manager.users.${username}.imports = [
      config.flake.modules.homeManager.base
    ];
  };
}
