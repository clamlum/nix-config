{ config, ... }:
let
  inherit (config.flake.meta) username;
in
{
  flake.modules.nixos.configuration =
    { config, lib, ... }:
    {
      nix.settings = {
        trusted-users = [ "root" ];
      };

      programs.nh = {
        enable = true;
        flake = "${config.vars.configPath}?submodules=1";
        clean = {
          enable = lib.mkDefault true;
          dates = lib.mkDefault "weekly";
          extraArgs = lib.mkDefault "--keep-since 14d --keep 3";
        };
      };

      services.btrfs.autoScrub = {
        enable = lib.mkDefault true;
        interval = lib.mkDefault "monthly";
      };

      boot.supportedFilesystems = [ "nfs" ];

      fileSystems."/mnt/share" = {
        device = "192.168.2.20:/mnt/drive/media/library";
        fsType = "nfs4";
        options = [
          "_netdev"
          "soft"
          "timeo=30"
          "retrans=2"
          "x-systemd.automount"
          "noauto"
          "x-systemd.idle-timeout=600"
          "x-systemd.mount-timeout=10s"
          "nofail"
          "x-gvfs-show"
        ];
      };

      networking.networkmanager.enable = true;

      boot.kernel.sysctl = {
        "net.ipv4.conf.all.arp_ignore" = 1;
        "net.ipv4.conf.default.arp_ignore" = 1;
        "net.ipv4.conf.all.arp_announce" = 2;
        "net.ipv4.conf.default.arp_announce" = 2;
      };

      services.openssh = {
        enable = true;
        openFirewall = lib.mkDefault true;
        settings = {
          PasswordAuthentication = false;
          KbdInteractiveAuthentication = false;
          PermitRootLogin = "no";
        };
      };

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

      users.users.${username} = {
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

      # Avoid pulling huge HTML doc outputs (e.g. python3-doc) into system-path;
      # keeps man pages enabled.
      documentation.doc.enable = false;

      environment.pathsToLink = [
        "/share/applications"
        "/share/xdg-desktop-portal"
      ];

      environment.etc."ssl/cert.pem".source = "/etc/ssl/certs/ca-certificates.crt";

      environment.sessionVariables = {
        SSL_CERT_FILE = "/etc/ssl/certs/ca-certificates.crt";
        REQUESTS_CA_BUNDLE = "/etc/ssl/certs/ca-certificates.crt";
      };
    };
}
