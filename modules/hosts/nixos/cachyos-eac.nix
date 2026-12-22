{ inputs, ... }:
{
  flake.modules.nixos.nixos = {
    imports = [
      inputs.eac.nixosModules.default
    ];

    cachyosEac = {
      kernel.enable = true;
      bootloader = {
        enable = true;
        defaultToEac = true;
      };
      service.enable = true;
    };
  };
}
