{
  flake.modules.nixos.audio =
    { pkgs, ... }:
    {
      security.rtkit.enable = true;

      services.pulseaudio.enable = false;

      services.pipewire = {
        enable = true;
        alsa.enable = true;
        alsa.support32Bit = pkgs.stdenv.hostPlatform.isx86_64;
        pulse.enable = true;
        wireplumber.enable = true;
      };

      environment.systemPackages = [
        pkgs.wireplumber
        pkgs.pavucontrol
        pkgs.alsa-utils
      ];
    };
}
