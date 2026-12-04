{ inputs, ... }:
{
  flake.modules.nixos.nixos = {
    imports = [
      inputs.nixos-cachyos-eac.nixosModules.default
    ];

    cachyosEac = {
      kernel.enable = true;
      bootloader.enable = true;
      service.enable = true;
    };
  };
}
