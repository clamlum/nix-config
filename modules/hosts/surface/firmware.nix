{
  flake.modules.nixos.surface-firmware =
    { pkgs, lib, ... }:
    let
      sl7-firmware = pkgs.stdenvNoCC.mkDerivation {
        pname = "surface-laptop-7-firmware";
        version = "26100.25.013.35106.0";

        src = pkgs.fetchurl {
          url = "https://mirror.clamlum.com/surface/SurfaceLaptop7_ARM_Win11_26100_26.101.6391.0.msi";
          hash = "sha256-TEZAIF+hgcx6ybwUw1kD0xR1N8virolAuirejnriUwU=";
        };

        nativeBuildInputs = [ pkgs.msitools ];
        dontUnpack = true;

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

        buildPhase = ''
          runHook preBuild
          mkdir extracted
          msiextract -C extracted "$src"
          search_path="extracted/SurfaceUpdate"
          mkdir -p out/qcom/x1e80100/microsoft
          for f in $fwFiles; do
            fw_path=$(find "$search_path" -type f -name "$f" -print -quit)
            [[ -n "$fw_path" ]] && cp -v "$fw_path" "out/qcom/x1e80100/microsoft/"
          done
          runHook postBuild
        '';

        installPhase = ''
          runHook preInstall
          mkdir -p $out/lib/firmware
          cp -r out/qcom $out/lib/firmware/
          runHook postInstall
        '';

        meta.license = lib.licenses.unfree;
      };
    in
    {
      hardware.firmware = [ sl7-firmware ];
    };
}
