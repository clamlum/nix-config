{
  flake.modules.nixos.nixos =
    { pkgs, ... }:
    {
      hardware.graphics = {
        enable = true;
        enable32Bit = true;
      };

      environment.systemPackages = [
        pkgs.nvtop
      ];

      wrappers.btop.package = pkgs.btop-rocm;

      services.lact.enable = true;

      hardware.amdgpu.overdrive.enable = true;

      programs.coolercontrol.enable = true;
    };
}
