{
  flake.modules.nixos.surface-firmware =
    { pkgs, lib, ... }:
    let
      fwFiles = [
        "adsp_dtbs.elf"
        "adspr.jsn"
        "adsps.jsn"
        "adspua.jsn"
        "battmgr.jsn"
        "cdsp_dtbs.elf"
        "cdspr.jsn"
        "qcadsp8380.mbn"
        "qccdsp8380.mbn"
        "qcdxkmsuc8380.mbn"
      ];

      # Reuse the already-extracted x1e80100-firmware (from surface.nix overlay)
      # instead of downloading and extracting the 500+ MiB MSI a second time.
      sl7-firmware = pkgs.runCommand "surface-laptop-7-firmware" { } ''
        src="${pkgs.x1e80100-firmware}/lib/firmware/qcom/x1e80100/microsoft/Romulus"
        dst="$out/lib/firmware/qcom/x1e80100/microsoft"
        mkdir -p "$dst"
        for f in ${lib.escapeShellArgs fwFiles}; do
          if [ ! -e "$src/$f" ]; then
            echo "surface-firmware: missing expected file $src/$f" >&2
            exit 1
          fi
          ln -s "$src/$f" "$dst/$f"
        done
      '';
    in
    {
      hardware.firmware = [ sl7-firmware ];
    };
}
