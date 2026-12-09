{ inputs, config, ... }:
let
  inherit (config.flake.meta) username;
in
{
  flake.modules.nixos.surface =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    let
      crossPkgs = import pkgs.path {
        localSystem = "x86_64-linux";
        crossSystem = "aarch64-linux";
      };

      crossKernel =
        (inputs.x1e-nixos.nixosModules.kernel {
          pkgs = crossPkgs;
          inherit lib;
        }).boot.kernelPackages;

      crossKernelModules =
        let
          m = inputs.x1e-nixos.nixosModules.kernel-modules {
            inherit config lib;
            pkgs = crossPkgs;
          };
          kernel = config.boot.kernelPackages.kernel;
          crossMakeFlags = lib.escapeShellArgs kernel.commonMakeFlags;
          patchForCross =
            drv:
            drv.overrideAttrs (old: {
              depsBuildBuild = (old.depsBuildBuild or [ ]) ++ [ crossPkgs.buildPackages.stdenv.cc ];
              nativeBuildInputs =
                (map (p: if (p.pname or "") == "kmod" then crossPkgs.buildPackages.kmod else p) (
                  old.nativeBuildInputs or [ ]
                ))
                ++ [ crossPkgs.buildPackages.kmod ];
              buildPhase = builtins.replaceStrings [ "make " ] [ "make ${crossMakeFlags} " ] old.buildPhase;
              installPhase = builtins.replaceStrings [ "make " ] [ "make ${crossMakeFlags} " ] old.installPhase;
            });
        in
        map patchForCross m.config.boot.extraModulePackages;
    in
    {
      boot.kernelPackages = lib.mkForce crossKernel;
      boot.extraModulePackages = lib.mkForce crossKernelModules;

      nix.distributedBuilds = true;
      nix.buildMachines = [
        {
          hostName = "192.168.2.14";
          system = "x86_64-linux";
          sshUser = "nixremote";
          sshKey = "/home/${username}/.ssh/id_ed25519";
          publicHostKey = "c3NoLWVkMjU1MTkgQUFBQUMzTnphQzFsWkRJMU5URTVBQUFBSUhCSTAyaTk2VWdybmZmV3lpbkhUQVM0M0xROTYvRnd5NTFnS285TktrVXQgcm9vdEBuaXgtY2FjaGUK";
          maxJobs = 16;
          speedFactor = 4;
          supportedFeatures = [
            "nixos-test"
            "benchmark"
            "big-parallel"
            "kvm"
          ];
        }
      ];

      nix.settings.builders-use-substitutes = true;
    };
}
