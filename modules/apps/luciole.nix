{ inputs, ... }:
{
  flake.modules.nixos.luciole =
    { ... }:
    {
      imports = [ inputs.luciole.nixosModules.default ];

      services.gvfs.enable = true;

      programs.luciole.enable = true;
    };
}
