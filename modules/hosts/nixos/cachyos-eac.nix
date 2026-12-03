{ inputs, ... }:
{
  flake.modules.nixos.nixos = {
    imports = [
      inputs.nix-cachyos-kernel.nixosModules.cachyos-eac
    ];

    nixpkgs.overlays = [
      inputs.nix-cachyos-kernel.overlays.pinned
      (_final: prev: {
        cachyosKernels = prev.cachyosKernels // {
          linuxPackages-cachyos-eac = prev.cachyosKernels.linuxPackages-cachyos-eac.extend (
            _: _: {
              inherit (prev.linuxPackages_latest) cpupower;
            }
          );

          # Upstream install.sh writes $spec/kernel-params without init=<toplevel>/init,
          # causing systemd-initrd (enabled by Lanzaboote) to drop into rescue mode.
          cachyos-eac-install = prev.cachyosKernels.cachyos-eac-install.overrideAttrs (old: {
            text = builtins.replaceStrings
              [ ''opts=$(cat "$spec/kernel-params")'' ]
              [
                ''
                  opts=$(cat "$spec/kernel-params")
                  case " $opts " in
                    *" init="*) : ;;
                    *)
                      spec_init="$(readlink -f "$spec")/init"
                      [ -e "$spec_init" ] || die "$spec_init is missing; cannot determine NixOS init path"
                      opts="init=$spec_init $opts"
                      ;;
                  esac''
              ]
              old.text;
          });

          # Also set systemd-boot's one-shot entry to cachyos-eac.conf so rebooting
          # into the CachyOS-signed bootloader lands straight in CachyOS (EAC).
          cachyos-eac-boot-once = prev.cachyosKernels.cachyos-eac-boot-once.overrideAttrs (old: {
            text = builtins.replaceStrings
              [ ''efibootmgr --bootnext "$num" || die "efibootmgr failed to set BootNext"'' ]
              [
                ''
                  efibootmgr --bootnext "$num" || die "efibootmgr failed to set BootNext"
                  bootctl set-oneshot cachyos-eac.conf || die "bootctl failed to set one-shot entry"''
              ]
              old.text;
          });
        };
      })
    ];

    # EasyAntiCheat_EOS_Setup installs its binary and systemd units into FHS paths
    # without creating missing parent directories.
    systemd.tmpfiles.rules = [
      "d /usr/lib 0755 root root -"
      "d /usr/lib/systemd 0755 root root -"
      "d /usr/lib/systemd/system 0755 root root -"
      "d /usr/local 0755 root root -"
      "d /usr/local/bin 0755 root root -"
    ];

    cachyos-eac.enable = true;
  };
}
