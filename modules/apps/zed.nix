{
  flake.modules.generic.zed =
    { lib, pkgs, ... }:
    let
      caBundle = "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt";

      zed-wrapped = pkgs.symlinkJoin {
        name = "zed-editor-wrapped";
        paths = [ pkgs.zed-editor ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          for bin in "$out/bin/zeditor" "$out/bin/zed"; do
            if [ -e "$bin" ]; then
              wrapProgram "$bin" \
                --set SSL_CERT_FILE "${caBundle}" \
                --set REQUESTS_CA_BUNDLE "${caBundle}"
            fi
          done
        '';
      };
    in
    {
      environment.systemPackages = [
        zed-wrapped
        pkgs.nil
        pkgs.nixd
        pkgs.nixfmt
      ]
      ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
        pkgs.kdePackages.qtdeclarative
      ];
    };
}
