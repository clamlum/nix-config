{ config, ... }:
let
  inherit (config.flake.meta) username;
in
{
  flake.modules.nixos.nixos =
    { pkgs, ... }:
    {
      programs.virt-manager.enable = true;

      users.groups.libvirtd.members = [ username ];

      virtualisation.libvirtd = {
        enable = true;
        qemu = {
          package = pkgs.qemu_kvm;
          swtpm.enable = true;
        };
      };

      virtualisation.spiceUSBRedirection.enable = true;

      environment.systemPackages = with pkgs; [
        dnsmasq
        nftables
        docker-compose
      ];

      networking.firewall.trustedInterfaces = [ "virbr0" ];

      boot.kernelModules = [
        "bridge"
        "br_netfilter"
        "tun"
        "nf_nat"
        "iptable_nat"
      ];

      virtualisation.podman = {
        enable = true;
        dockerSocket.enable = true;
        defaultNetwork.settings.dns_enabled = true;
      };
    };
}
