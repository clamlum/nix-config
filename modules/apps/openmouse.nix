{ inputs, ... }:
{
  flake.modules.nixos.openmouse =
    { lib, pkgs, ... }:
    let
      openmouse-bridge = pkgs.rustPlatform.buildRustPackage rec {
        pname = "openmouse-bridge";
        version = inputs.openmouse-bridge.shortRev or "main";

        src = inputs.openmouse-bridge;

        patches = [
          ../../resources/openmouse/egg-4k-dongle-unwedge.patch
        ];

        cargoLock.lockFile = "${src}/Cargo.lock";

        nativeBuildInputs = with pkgs; [
          pkg-config
          wrapGAppsHook3
        ];

        buildInputs = with pkgs; [
          udev
          gtk3
          glib
          cairo
          pango
          gdk-pixbuf
          atk
          libayatana-appindicator
          libxkbcommon
          libxcb
          libx11
        ];

        runtimeLibs = with pkgs; [
          libglvnd
          libxkbcommon
          wayland
          libx11
          libxcursor
          libxi
          libxrandr
          libayatana-appindicator
        ];

        preFixup = ''
          gappsWrapperArgs+=(
            --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath runtimeLibs}"
          )
        '';

        doCheck = false;

        meta.mainProgram = "openmouse-bridge";
      };
    in
    {
      environment.systemPackages = [ openmouse-bridge ];

      services.udev.packages = [
        (pkgs.writeTextFile {
          name = "openmouse-udev-rules";
          destination = "/etc/udev/rules.d/70-openmouse.rules";
          text = ''
            SUBSYSTEM=="hidraw", ATTRS{idVendor}=="3367", TAG+="uaccess"
          '';
        })
      ];

      systemd.user.services.openmouse-bridge = {
        description = "OpenMouse Bridge";
        wantedBy = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];
        requisite = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        serviceConfig = {
          ExecStart = lib.getExe openmouse-bridge;
          Restart = "on-failure";
          RestartSec = 3;
        };
      };
    };
}
