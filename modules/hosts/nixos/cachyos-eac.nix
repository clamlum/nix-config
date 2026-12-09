{ inputs, ... }:
{
  flake.modules.nixos.nixos = {
    imports = [
      inputs.nixos-cachyos-eac.nixosModules.default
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
