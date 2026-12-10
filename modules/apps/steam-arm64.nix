{ inputs, ... }:
let
  mkSteamArm64 =
    pkgs:
    let
      pkgsStable = import inputs.nixpkgs-stable {
        system = pkgs.stdenv.hostPlatform.system;
      };
    in
    pkgs.callPackage (
      {
        lib,
        buildFHSEnv,
        makeDesktopItem,
        runCommand,
        symlinkJoin,
        writeShellScript,
        writeText,
        alsa-lib,
        at-spi2-core,
        bash,
        cairo,
        coreutils,
        cups,
        curl,
        dbus,
        expat,
        file,
        findutils,
        fontconfig,
        freetype,
        gdk-pixbuf,
        glib,
        glibc,
        gnugrep,
        gnused,
        gnutar,
        gtk3,
        gzip,
        ibus,
        libasyncns,
        libcap,
        libdrm,
        libgbm,
        libglvnd,
        libice,
        libnotify,
        libpng,
        libpulseaudio,
        libsm,
        libudev0-shim,
        libva,
        libvdpau,
        libx11,
        libxcb,
        libxcomposite,
        libxcrypt,
        libxcursor,
        libxdamage,
        libxext,
        libxfixes,
        libxi,
        libxinerama,
        libxkbcommon,
        libxrandr,
        libxrender,
        libxtst,
        lsb-release,
        lsof,
        mangohud,
        networkmanager,
        nspr,
        nss,
        openal,
        pango,
        pciutils,
        pipewire,
        procps,
        proton-ge-bin,
        python3,
        SDL2,
        udev,
        unzip,
        usbutils,
        util-linux,
        vulkan-loader,
        wayland,
        xdg-user-dirs,
        xdg-utils,
        xz,
        zenity,
        extraCompatPackages ? [ proton-ge-bin ],
        extraLibraries ? [ ],
        extraPkgs ? [ ],
        extraArgs ? "",
      }:
      let
        # Steam's native binaries export internal libpng symbols that collide with
        # system cairo/gdk-pixbuf/freetype unless libpng resolves its own calls
        # symbolically.
        libpngSymbolic = libpng.overrideAttrs (old: {
          preConfigure = (old.preConfigure or "") + ''
            export LDFLAGS="''${LDFLAGS:-} -Wl,-Bsymbolic-functions"
          '';
        });

        # steamui.so and vgui2_s.so still link libgtk-x11-2.0.so.0; pull gtk2 from
        # nixpkgs-stable (nixos-26.05) since gtk2 is marked broken in unstable.
        gtk2Compat = pkgsStable.gtk2;

        runtimeLibraries = [
          # Core / libc / runtime
          glibc
          libxcrypt
          libcap
          udev
          libudev0-shim
          libpngSymbolic

          # Steam diagnostics / driver query
          SDL2

          # Chromium / steamwebhelper
          nss
          nspr
          dbus
          cups
          expat
          alsa-lib
          ibus
          at-spi2-core
          networkmanager

          # GLib / GTK
          glib
          gtk2Compat
          gtk3
          gdk-pixbuf

          # Graphics / video acceleration
          libglvnd
          libdrm
          libgbm
          libva
          libvdpau
          vulkan-loader

          # Audio
          pipewire
          libpulseaudio
          libasyncns
          openal

          # Fonts / text rendering
          fontconfig
          freetype
          cairo
          pango

          # X11
          libx11
          libxcb
          libxcomposite
          libxcursor
          libxdamage
          libxext
          libxfixes
          libxi
          libxinerama
          libxrandr
          libxrender
          libxtst
          libice
          libsm

          # Wayland
          wayland
          libxkbcommon
        ]
        ++ extraLibraries;

        xorgLocale = runCommand "xorg-locale" { } ''
          mkdir -p $out
          ln -s ${libx11}/share $out/share
        '';

        fhsTools = [
          bash
          coreutils
          curl
          file
          findutils
          glibc.bin
          gnugrep
          gnused
          gnutar
          gzip
          libnotify
          lsb-release
          lsof
          mangohud
          pciutils
          procps
          python3
          unzip
          usbutils
          util-linux
          xdg-user-dirs
          xdg-utils
          xorgLocale
          xz
          zenity
        ]
        ++ extraPkgs;

        extraCompatPaths = lib.makeSearchPathOutput "steamcompattool" "" extraCompatPackages;

        installerScript = writeText "install-steam-arm64.py" ''
          import fcntl
          import hashlib
          import os
          import re
          import shutil
          import stat
          import struct
          import subprocess
          import sys
          import time
          import zipfile
          from pathlib import Path, PurePosixPath

          CURL = "${curl}/bin/curl"
          CDN = "https://client-update.steamstatic.com/"
          MANIFEST = "steam_client_publicbeta_linuxarm64"
          NATIVE_ELFS = (
              "steamrtarm64/steam",
              "steamrtarm64/steamclient.so",
              "steamrtarm64/steamwebhelper",
          )
          EXEC_DIRS = (
              "steamrtarm64",
              "steamrtarm64/pv-runtime",
              "steamrt64",
              "linuxarm64",
          )


          def log(msg):
              print(f"steam-arm64: {msg}", file=sys.stderr, flush=True)


          def fetch_manifest():
              url = CDN + MANIFEST
              # Prefer IPv4 first because Valve's CDN frequently stalls over IPv6,
              # then fall back to default routing for IPv6-only networks.
              for proto_args in (["-4"], []):
                  res = subprocess.run(
                      [CURL, *proto_args, "--fail", "--silent", "--show-error", "--location", "--connect-timeout", "15", "--max-time", "60", url],
                      capture_output=True,
                  )
                  if res.returncode == 0 and res.stdout:
                      return res.stdout
              sys.exit("steam-arm64: failed to fetch Valve ARM64 publicbeta manifest")


          def parse_manifest(text):
              entries = []
              for name, block in re.findall(r'"([^"\n]+)"\s*\{([^{}]+)\}', text):
                  values = dict(re.findall(r'"([^"\n]+)"\s*"([^"\n]+)"', block))
                  if "file" in values and "sha2" in values and "size" in values:
                      entries.append(dict(package=name, **values))
              if not entries:
                  sys.exit("steam-arm64: Valve ARM64 manifest listed no archives")
              return entries


          def verify_file(path, expected_size, expected_sha2):
              if not path.is_file() or path.stat().st_size != expected_size:
                  return False
              with path.open("rb") as f:
                  digest = hashlib.file_digest(f, "sha256").hexdigest()
              return digest.lower() == expected_sha2.lower()


          def download_entry(entry, downloads, index, total):
              filename = entry["file"]
              expected_size = int(entry["size"])
              expected_sha2 = entry["sha2"].lower()
              target = downloads / filename

              if verify_file(target, expected_size, expected_sha2):
                  log(f"[{index}/{total}] {entry['package']}: cached")
                  return target

              part = target.with_name(filename + ".part")
              url = CDN + filename
              label = f"[{index}/{total}] {entry['package']}"

              if part.exists() and part.stat().st_size > expected_size:
                  part.unlink()

              for attempt in range(1, 5):
                  log(f"{label}: downloading {expected_size / (1024 * 1024):.1f} MiB (attempt {attempt}/4)")
                  # Try IPv4 first on attempts 1-3 (Valve's CDN frequently blackholes IPv6),
                  # then fall back to default routing on attempt 4 for IPv6-only networks.
                  proto_args = ["-4"] if attempt < 4 else []
                  cmd = [
                      CURL,
                      *proto_args,
                      "--fail",
                      "--location",
                      "--continue-at", "-",
                      "--connect-timeout", "15",
                      "--speed-limit", "32768",
                      "--speed-time", "20",
                      "--output", str(part),
                      url,
                  ]
                  if not sys.stderr.isatty():
                      cmd.extend(["--silent", "--show-error"])
                  res = subprocess.run(cmd)
                  if res.returncode == 0 and verify_file(part, expected_size, expected_sha2):
                      part.rename(target)
                      return target
                  if res.returncode == 0:
                      log(f"{label}: checksum/size mismatch; discarding partial file")
                      part.unlink(missing_ok=True)
                  else:
                      log(f"{label}: curl exited {res.returncode}; retrying...")
                  time.sleep(2 * attempt)

              sys.exit(f"steam-arm64: failed to fetch {filename}")


          def safe_extract(archive, out_dir):
              base = out_dir.resolve()
              with zipfile.ZipFile(archive) as zf:
                  for info in zf.infolist():
                      rel = PurePosixPath(info.filename.replace("\\", "/"))
                      if rel.is_absolute() or ".." in rel.parts:
                          sys.exit(f"steam-arm64: unsafe path in {archive.name}: {info.filename}")
                      dst = out_dir / rel
                      if not dst.parent.resolve().is_relative_to(base):
                          sys.exit(f"steam-arm64: path escapes root: {info.filename}")
                      mode = info.external_attr >> 16
                      if info.is_dir() or stat.S_ISDIR(mode):
                          dst.mkdir(parents=True, exist_ok=True)
                          continue
                      dst.parent.mkdir(parents=True, exist_ok=True)
                      data = zf.read(info)
                      if dst.is_symlink() or dst.exists():
                          dst.unlink()
                      if stat.S_ISLNK(mode):
                          link_target = data.decode()
                          if Path(link_target).is_absolute() or not (dst.parent / link_target).resolve().is_relative_to(base):
                              sys.exit(f"steam-arm64: unsafe symlink in {archive.name}: {info.filename} -> {link_target}")
                          dst.symlink_to(link_target)
                      else:
                          dst.write_bytes(data)
                          dst.chmod(stat.S_IMODE(mode) or 0o644)


          def fix_executable_bits(root):
              for top_script in ("steam.sh", "steam_msg.sh"):
                  p = root / top_script
                  if p.is_file():
                      p.chmod(p.stat().st_mode | 0o111)
              for rel_dir in EXEC_DIRS:
                  d = root / rel_dir
                  if not d.is_dir():
                      continue
                  for p in d.iterdir():
                      if not p.is_file() or p.is_symlink():
                          continue
                      if p.name.endswith(".so") or ".so." in p.name:
                          continue
                      try:
                          head = p.read_bytes()[:4]
                      except OSError:
                          continue
                      if head == b"\x7fELF" or head.startswith(b"#!"):
                          p.chmod(p.stat().st_mode | 0o111)


          def main():
              if len(sys.argv) < 3:
                  sys.exit("usage: install-steam-arm64.py <steam_root> <cache_dir> [--fix-perms]")
              steam_root = Path(sys.argv[1]).expanduser().resolve()
              if len(sys.argv) == 4 and sys.argv[3] == "--fix-perms":
                  fix_executable_bits(steam_root)
                  return

              downloads = Path(sys.argv[2]).expanduser().resolve()
              downloads.mkdir(parents=True, exist_ok=True)

              lock_path = downloads / ".install.lock"
              with lock_path.open("w") as lock_file:
                  try:
                      fcntl.flock(lock_file.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
                  except BlockingIOError:
                      log("another steam-arm64 install is already in progress; waiting...")
                      fcntl.flock(lock_file.fileno(), fcntl.LOCK_EX)

                  if (steam_root / "steamrtarm64/steam").is_file() and os.access(steam_root / "steamrtarm64/steam", os.X_OK):
                      fix_executable_bits(steam_root)
                      log("native ARM64 Steam client is already installed")
                      return

                  log("fetching Valve native ARM64 publicbeta manifest...")
                  manifest_bytes = fetch_manifest()
                  entries = parse_manifest(manifest_bytes.decode("utf-8"))

                  partial = steam_root.with_name(steam_root.name + ".partial")
                  if partial.exists():
                      shutil.rmtree(partial)
                  partial.mkdir(parents=True)

                  for idx, entry in enumerate(entries, 1):
                      archive = download_entry(entry, downloads, idx, len(entries))
                      safe_extract(archive, partial)

                  for rel in NATIVE_ELFS:
                      binary = partial / rel
                      if not binary.is_file():
                          sys.exit(f"steam-arm64: manifest did not provide {rel}")
                      head = binary.read_bytes()[:20]
                      if len(head) < 20 or head[:4] != b"\x7fELF" or struct.unpack_from("<H", head, 18)[0] != 183:
                          sys.exit(f"steam-arm64: {rel} is not an AArch64 ELF binary")

                  fix_executable_bits(partial)

                  (partial / "package").mkdir(exist_ok=True)
                  (partial / "package/beta").write_text("publicbeta\n")
                  (partial / "package" / MANIFEST).write_bytes(manifest_bytes)
                  (partial / "logs").mkdir(exist_ok=True)

                  if steam_root.exists():
                      # Merge into an existing Steam directory (preserves steamapps/userdata)
                      for item in partial.iterdir():
                          dst = steam_root / item.name
                          if item.is_dir() and not item.is_symlink():
                              shutil.copytree(item, dst, symlinks=True, dirs_exist_ok=True)
                          else:
                              if dst.is_symlink() or dst.is_file():
                                  dst.unlink()
                              shutil.move(str(item), str(dst))
                      shutil.rmtree(partial)
                  else:
                      steam_root.parent.mkdir(parents=True, exist_ok=True)
                      partial.rename(steam_root)

                  log(f"native ARM64 Steam client installed in {steam_root}")


          if __name__ == "__main__":
              main()
        '';

        launchScript = writeShellScript "steam-arm64-launch" ''
          set -euo pipefail

          steam_root="''${STEAM_ARM64_ROOT:-''${XDG_DATA_HOME:-$HOME/.local/share}/Steam}"
          steam_runtime="$steam_root/steamrtarm64"
          cache_dir="''${XDG_CACHE_HOME:-$HOME/.cache}/steam-arm64/downloads"

          # Raise open-file soft limit for Steam CEF and Proton/Wine.
          ulimit -Sn "$(ulimit -Hn)" 2>/dev/null || true

          if [ ! -x "$steam_runtime/steam" ]; then
            if [ ! -t 2 ] && command -v notify-send >/dev/null 2>&1; then
              notify-send -a Steam "Steam (ARM64)" "Downloading Valve's native ARM64 Steam client (first run)..." 2>/dev/null || true
            fi
            ${python3}/bin/python3 ${installerScript} "$steam_root" "$cache_dir"
          else
            # Ensure helper binaries/scripts extracted from Valve zips keep +x permissions.
            ${python3}/bin/python3 ${installerScript} "$steam_root" "$cache_dir" --fix-perms
          fi

          safe_symlink() {
            local target="$1"
            local link="$2"
            if [ -e "$link" ] && [ ! -L "$link" ]; then
              echo "steam-arm64: refusing to overwrite non-symlink $link" >&2
              exit 1
            fi
            ln -sfnT "$target" "$link"
          }

          mkdir -p "$steam_root/package" "$HOME/.steam"
          if [ ! -f "$steam_root/package/beta" ]; then
            printf '%s\n' "publicbeta" > "$steam_root/package/beta"
          fi

          touch "$steam_root/.steam-enable-steamrt64-client"
          safe_symlink "$steam_root" "$HOME/.steam/steam"
          safe_symlink "$steam_root" "$HOME/.steam/root"
          if [ -e "$steam_root/linuxarm64" ]; then
            safe_symlink "$steam_root/linuxarm64" "$HOME/.steam/sdkarm64"
          fi

          # Expose ARM64 SteamLinuxRuntime_4 launcher tools once Steam downloads them.
          runtime_tools="$steam_root/steamapps/common/SteamLinuxRuntime_4-arm64/pressure-vessel/bin"
          if [ -d "$runtime_tools" ]; then
            export PATH="$runtime_tools:$PATH"
          fi

          ${lib.optionalString (extraCompatPaths != "") ''
            if [ -n "''${STEAM_EXTRA_COMPAT_TOOLS_PATHS:-}" ]; then
              export STEAM_EXTRA_COMPAT_TOOLS_PATHS="${extraCompatPaths}:$STEAM_EXTRA_COMPAT_TOOLS_PATHS"
            else
              export STEAM_EXTRA_COMPAT_TOOLS_PATHS="${extraCompatPaths}"
            fi
          ''}

          # Prefer Valve's bundled ARM64 libraries, then symbolic libpng, then FHS/host GPU libs.
          export LD_LIBRARY_PATH="$steam_runtime:$steam_runtime/libs:${libpngSymbolic}/lib:/usr/lib:/run/opengl-driver/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
          unset STEAM_RUNTIME STEAM_RUNTIME_LIBRARY_PATH

          cd "$steam_root"

          restarts=0
          restart_limit="''${STEAM_ARM64_RESTART_LIMIT:-8}"
          while true; do
            if [ ! -x "$steam_runtime/steam" ]; then
              echo "steam-arm64: $steam_runtime/steam missing after update" >&2
              exit 2
            fi

            if "$steam_runtime/steam" -beta publicbeta ${extraArgs} "$@"; then
              status=0
            else
              status=$?
            fi

            # Exit code 42 requests a client restart after applying a self-update.
            if [ "$status" -ne 42 ]; then
              exit "$status"
            fi

            restarts=$((restarts + 1))
            if [ "$restarts" -gt "$restart_limit" ]; then
              echo "steam-arm64: exceeded restart limit ($restart_limit)" >&2
              exit 42
            fi
            echo "steam-arm64: client requested restart ($restarts/$restart_limit)..." >&2
          done
        '';

        mkRuntimeEnv =
          {
            pname,
            runScript,
            extraInstallCommands ? "",
          }:
          buildFHSEnv {
            inherit pname runScript extraInstallCommands;
            version = "publicbeta-arm64";
            multiArch = false;
            includeClosures = true;
            privateTmp = true;

            targetPkgs = _: runtimeLibraries ++ fhsTools;

            # Avoid ldconfig symlink loops in nested pressure-vessel containers.
            extraBuildCommands = ''
              if [ -e "$out/usr/bin/ldconfig" ] && [ -d "$out/usr/sbin" ]; then
                cp -f "$out/usr/bin/ldconfig" "$out/usr/sbin/ldconfig"
              fi
            '';

            extraBwrapArgs = [
              "--bind /etc/zoneinfo /usr/share/zoneinfo"
              "--bind-try /tmp/dumps /tmp/dumps"
            ];

            profile = ''
              unset GIO_EXTRA_MODULES
              export SDL_JOYSTICK_DISABLE_UDEV=1
              export GTK_IM_MODULE='xim'

              export XDG_DATA_DIRS="/run/opengl-driver/share:/usr/share:''${XDG_DATA_DIRS:-}"
              export LIBGL_DRIVERS_PATH=/run/opengl-driver/lib/dri
              export __EGL_VENDOR_LIBRARY_DIRS=/run/opengl-driver/share/glvnd/egl_vendor.d
              export LIBVA_DRIVERS_PATH=/run/opengl-driver/lib/dri
              export VDPAU_DRIVER_PATH=/run/opengl-driver/lib/vdpau

              # Help pressure-vessel resolve timezone cleanly inside the FHS sandbox.
              if [ -z "''${TZ+x}" ]; then
                tz="$(readlink -f /etc/localtime | ${gnugrep}/bin/grep -P -o '(?<=/zoneinfo/).*$' || true)"
                if [ -n "$tz" ]; then
                  export TZ="$tz"
                  ln -sf "/usr/share/zoneinfo/$tz" /etc/localtime 2>/dev/null || true
                fi
              fi
            '';
          };

        desktopItem = makeDesktopItem {
          name = "steam";
          desktopName = "Steam";
          comment = "Native ARM64 Steam client (public beta)";
          exec = "steam %U";
          icon = "steam";
          terminal = false;
          categories = [
            "Game"
            "Network"
          ];
          mimeTypes = [
            "x-scheme-handler/steam"
            "x-scheme-handler/steamlink"
          ];
        };

        steamFhs = mkRuntimeEnv {
          pname = "steam";
          runScript = launchScript;
          extraInstallCommands = ''
            ln -s steam "$out/bin/steam-arm64"
          '';
        };

        steamRun = mkRuntimeEnv {
          pname = "steam-run";
          runScript = writeShellScript "steam-run-arm64" ''
            if [ $# -eq 0 ]; then
              echo "Usage: steam-run command-to-run [args...]" >&2
              exit 1
            fi
            exec "$@"
          '';
        };
      in
      symlinkJoin {
        name = "steam-arm64";
        paths = [
          steamFhs
          steamRun
          desktopItem
        ];

        passthru = {
          inherit runtimeLibraries;
          run = steamRun;
        };

        meta = {
          description = "Native ARM64 Steam client (Valve public beta) in a NixOS FHS environment";
          homepage = "https://store.steampowered.com/";
          license = lib.licenses.unfree;
          platforms = [ "aarch64-linux" ];
          mainProgram = "steam";
        };
      }
    ) { };

  overlay = final: _prev: {
    steam-arm64 = mkSteamArm64 final;
  };
in
{
  flake.overlays.steam-arm64 = overlay;

  perSystem =
    { system, lib, ... }:
    {
      packages = lib.optionalAttrs (system == "aarch64-linux") {
        steam-arm64 = mkSteamArm64 (
          import inputs.nixpkgs {
            inherit system;
            config.allowUnfree = true;
          }
        );
      };
    };

  flake.modules.nixos.steam-arm64 =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      assertions = [
        {
          assertion = pkgs.stdenv.hostPlatform.isAarch64;
          message = "flake.modules.nixos.steam-arm64 is only supported on aarch64-linux.";
        }
      ];

      nixpkgs.overlays = [ overlay ];

      environment.systemPackages = [
        pkgs.steam-arm64
        pkgs.mangohud
        pkgs.vulkan-tools
      ];

      # Keep 32-bit x86 graphics disabled; ARM64 Steam uses native 64-bit Mesa (Freedreno/Turnip).
      hardware.graphics = {
        enable = true;
        enable32Bit = lib.mkForce false;
      };

      # Controller and Steam hardware udev rules.
      hardware.steam-hardware.enable = true;

      # Low-overhead Wine/Proton synchronization primitive (compiled as a module on Linux 7.3).
      boot.kernelModules = [ "ntsync" ];

      # Expose native ARM64 runtime & host graphics libraries for binaries launched outside the FHS env.
      programs.nix-ld = {
        enable = true;
        libraries =
          pkgs.steam-arm64.runtimeLibraries
          ++ [ config.hardware.graphics.package ]
          ++ config.hardware.graphics.extraPackages;
      };

      # Steam Remote Play + Local Network Game Transfers.
      networking.firewall = {
        allowedTCPPorts = [
          27036
          27037
          27040
        ];
        allowedUDPPortRanges = [
          {
            from = 27031;
            to = 27036;
          }
        ];
      };
    };
}
