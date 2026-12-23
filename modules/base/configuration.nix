{
  flake.modules.nixos.configuration =
    { config, ... }:
    {
      nix.settings = {
        trusted-users = [
          "root"
          "@wheel"
        ];
        extra-substituters = [ "https://cache.clamlum.com" ];
        extra-trusted-public-keys = [
          "cache.clamlum.com-1:8FNflsyvXRtarHntCPX5SGPyvXo/ESXgnauOfv0P2Pw="
        ];
      };

      networking.networkmanager.enable = true;

      boot.kernel.sysctl = {
        "net.ipv4.conf.all.arp_ignore" = 1;
        "net.ipv4.conf.default.arp_ignore" = 1;
        "net.ipv4.conf.all.arp_announce" = 2;
        "net.ipv4.conf.default.arp_announce" = 2;
      };

      services.openssh.enable = true;

      time.timeZone = "Pacific/Auckland";
      i18n.defaultLocale = "en_US.UTF-8";
      i18n.extraLocaleSettings = {
        LC_ADDRESS = "en_NZ.UTF-8";
        LC_IDENTIFICATION = "en_NZ.UTF-8";
        LC_MEASUREMENT = "en_NZ.UTF-8";
        LC_MONETARY = "en_NZ.UTF-8";
        LC_NAME = "en_NZ.UTF-8";
        LC_NUMERIC = "en_NZ.UTF-8";
        LC_TIME = "en_NZ.UTF-8";
      };

      users.users.clamt = {
        isNormalUser = true;
        extraGroups = [
          "networkmanager"
          "wheel"
          "video"
          "render"
        ];
        openssh.authorizedKeys.keys = [
          "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIH/sXIx+I7BCq6T4QfiEWqvh+E1d9+y4CrTijURf5Wsq clamt"
        ];
      };

      programs.nix-ld.enable = true;

      environment.pathsToLink = [
        "/share/applications"
        "/share/xdg-desktop-portal"
      ];

      environment.etc."ssl/cert.pem".source = "/etc/ssl/certs/ca-certificates.crt";

      environment.sessionVariables = {
        NH_OS_FLAKE = "${config.vars.configPath}?submodules=1";
        SSL_CERT_FILE = "/etc/ssl/certs/ca-certificates.crt";
        REQUESTS_CA_BUNDLE = "/etc/ssl/certs/ca-certificates.crt";
      };
    };
}
