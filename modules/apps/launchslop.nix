{ inputs, config, ... }:
let
  inherit (config.flake.meta) username;
in
{
  flake.modules.homeManager.launchslop = {
    imports = [
      inputs.launchslop.homeManagerModules.default
    ];
  };

  flake.modules.darwin.launchslop =
    { pkgs, ... }:
    let
      launchslopPkg = inputs.launchslop.packages.${pkgs.stdenv.hostPlatform.system}.default;
      edit-script = "${inputs.self.outPath}/scripts/launchslop/launchslop-edit.sh";
      launchslop-edit = pkgs.writeShellScript "launchslop-edit" ''
        export MENU_CLI="${launchslopPkg}/bin/menu-cli"
        export PATH="/run/current-system/sw/bin:/etc/profiles/per-user/${username}/bin:/nix/var/nix/profiles/default/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        exec ${pkgs.bash}/bin/bash "${edit-script}" "$@"
      '';
    in
    {
      home-manager.users.${username}.imports = [
        config.flake.modules.homeManager.launchslop
      ];

      services.skhd = {
        enable = true;
        skhdConfig = ''
          cmd + shift - space : ${launchslop-edit}
        '';
      };
    };
}
