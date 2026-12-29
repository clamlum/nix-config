{ self, ... }:
{
  perSystem =
    { pkgs, ... }:
    let
      formatter = pkgs.nixfmt-tree.override {
        settings.global.excludes = [
          "eac/**"
          "zsh-config/**"
        ];
      };
    in
    {
      inherit formatter;

      checks = {
        formatting =
          pkgs.runCommand "check-formatting"
            {
              nativeBuildInputs = [
                pkgs.findutils
                pkgs.nixfmt
              ];
            }
            ''
              find "${self}/modules" -type f -name '*.nix' -exec nixfmt --check "${self}/flake.nix" {} +
              touch "$out"
            '';

        deadnix =
          pkgs.runCommand "check-deadnix"
            {
              nativeBuildInputs = [ pkgs.deadnix ];
            }
            ''
              deadnix --fail --no-lambda-pattern-names \
                "${self}/flake.nix" \
                "${self}/modules"
              touch "$out"
            '';

        shellcheck =
          pkgs.runCommand "check-shellcheck"
            {
              nativeBuildInputs = [
                pkgs.findutils
                pkgs.shellcheck
              ];
            }
            ''
              find "${self}/scripts" -type f -name '*.sh' -exec shellcheck {} +
              touch "$out"
            '';
      };
    };
}
