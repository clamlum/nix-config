{ config, inputs, ... }:
let
  mkDiscordPhoenix =
    pkgs:
    pkgs.callPackage (
      {
        lib,
        stdenv,
        fetchurl,
        runCommand,
        nodejs_24,
        autoPatchelfHook,
        addDriverRunpath,
        makeDesktopItem,
        makeShellWrapper,
        wrapGAppsHook3,
        alsa-lib,
        at-spi2-atk,
        at-spi2-core,
        atk,
        cairo,
        cups,
        dbus,
        expat,
        fontconfig,
        freetype,
        gdk-pixbuf,
        glib,
        gst_all_1,
        gtk3,
        libappindicator,
        libdbusmenu,
        libdrm,
        libgbm,
        libglvnd,
        libnotify,
        libpulseaudio,
        libva,
        libx11,
        libxcb,
        libxcomposite,
        libxcursor,
        libxdamage,
        libxext,
        libxfixes,
        libxi,
        libxkbcommon,
        libxrandr,
        libxrender,
        libxscrnsaver,
        libxshmfence,
        libxtst,
        nspr,
        nss,
        pango,
        pipewire,
        systemdLibs,
        vulkan-loader,
        wayland,
        xdg-utils,
        withExperiments ? true,
      }:
      let
        targets = {
          x86_64-linux = {
            arch = "x64";
            manifestFile = ../../resources/manifests/discord-phoenix-x64.json;
          };
          aarch64-linux = {
            arch = "arm64";
            manifestFile = ../../resources/manifests/discord-phoenix-arm64.json;
          };
        };

        target =
          targets.${stdenv.hostPlatform.system}
            or (throw "discord-phoenix: unsupported system ${stdenv.hostPlatform.system}");

        manifest = builtins.fromJSON (builtins.readFile target.manifestFile);
        version = lib.concatMapStringsSep "." toString manifest.full.host_version;

        # Upstream Phoenix moved the experiment name &str to +2*width inside its
        # definition struct, so GOT/pointer-table entries point to slot - 2*width.
        patcherSrc = runCommand "discord-phoenix-patcher-patched" { } ''
          cp -r "${inputs.discord-phoenix-patcher}" "$out"
          chmod -R u+w "$out"
          substituteInPlace "$out/src/native/host.ts" \
            --replace-fail \
              'const definitions = new Set(slots);' \
              'const definitions = new Set(slots); for (const slot of [...slots]) { if (slot >= 2 * width) { definitions.add(slot - 2 * width); slots.add(slot - 2 * width); } }'
        '';

        runtimeLibs = map lib.getLib [
          alsa-lib
          at-spi2-atk
          at-spi2-core
          atk
          cairo
          cups
          dbus
          expat
          fontconfig
          freetype
          gdk-pixbuf
          glib
          gtk3
          libappindicator
          libdbusmenu
          libdrm
          libgbm
          libglvnd
          libnotify
          libpulseaudio
          libva
          libx11
          libxcb
          libxcomposite
          libxcursor
          libxdamage
          libxext
          libxfixes
          libxi
          libxkbcommon
          libxrandr
          libxrender
          libxscrnsaver
          libxshmfence
          libxtst
          nspr
          nss
          pango
          pipewire
          systemdLibs
          vulkan-loader
          wayland
          gst_all_1.gstreamer
          gst_all_1.gst-plugins-base
          gst_all_1.gst-plugins-bad
        ];

        desktopItem = makeDesktopItem {
          name = "discord-phoenix";
          desktopName = "Discord Phoenix";
          genericName = "Instant Messenger";
          comment = "Official Discord Phoenix build patched with DiscordPhoenixPatcher";
          exec = "discord-phoenix %U";
          icon = "discord";
          categories = [
            "Network"
            "InstantMessaging"
          ];
          startupWMClass = "discord-phoenix";
        };
      in
      stdenv.mkDerivation {
        pname = "discord-phoenix";
        inherit version;

        src = fetchurl {
          name = "discord-phoenix-${version}-linux-${target.arch}.distro";
          url = manifest.full.url;
          sha256 = manifest.full.package_sha256;
        };

        dontUnpack = true;
        dontStrip = true;
        dontWrapGApps = true;

        nativeBuildInputs = [
          nodejs_24
          autoPatchelfHook
          addDriverRunpath
          makeShellWrapper
          wrapGAppsHook3
        ];

        buildInputs = [
          stdenv.cc.cc.lib
          alsa-lib
          at-spi2-atk
          at-spi2-core
          atk
          cairo
          cups
          dbus
          expat
          gdk-pixbuf
          glib
          gtk3
          libgbm
          libpulseaudio
          libx11
          libxcb
          libxcomposite
          libxdamage
          libxext
          libxfixes
          libxkbcommon
          libxrandr
          nspr
          nss
          pango
          systemdLibs
          gst_all_1.gstreamer
          gst_all_1.gst-plugins-base
          gst_all_1.gst-plugins-good
          gst_all_1.gst-plugins-bad
          gst_all_1.gst-libav
        ];

        appendRunpaths = [
          "${placeholder "out"}/opt/discord-phoenix/lib/discord-phoenix"
          "${addDriverRunpath.driverLink}/lib"
        ]
        ++ map (p: "${p}/lib") runtimeLibs;

        buildPhase = ''
          runHook preBuild

          node "${patcherSrc}/scripts/patchDesktop.ts" \
            --input "$src" \
            --sha256 "${manifest.full.package_sha256}" \
            --platform linux \
            --architecture "${target.arch}" \
            ${lib.optionalString (!withExperiments) "--no-experiments"} \
            --output ./patched

          runHook postBuild
        '';

        installPhase = ''
          runHook preInstall

          mkdir -p "$out/opt/discord-phoenix" "$out/bin"
          cp -a patched/. "$out/opt/discord-phoenix/"

          install -Dm644 "${desktopItem}/share/applications/"* -t "$out/share/applications"

          runHook postInstall
        '';

        postFixup = ''
          makeShellWrapper "$out/opt/discord-phoenix/bin/discord-phoenix" "$out/bin/discord-phoenix" \
            "''${gappsWrapperArgs[@]}" \
            --suffix PATH : "${lib.makeBinPath [ xdg-utils ]}" \
            --suffix VK_ADD_DRIVER_FILES : "${addDriverRunpath.driverLink}/share/vulkan/icd.d"
        '';

        meta = {
          description = "Discord Phoenix desktop client patched with DiscordPhoenixPatcher";
          homepage = "https://github.com/Vendicated/DiscordPhoenixPatcher";
          license = lib.licenses.unfree;
          mainProgram = "discord-phoenix";
          platforms = builtins.attrNames targets;
          sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
        };
      }
    ) { };
in
{
  flake.overlays.discord-phoenix = final: _prev: {
    discord-phoenix = mkDiscordPhoenix final;
  };

  perSystem =
    { lib, pkgs, ... }:
    {
      packages = lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        discord-phoenix = mkDiscordPhoenix (
          import inputs.nixpkgs {
            system = pkgs.stdenv.hostPlatform.system;
            config.allowUnfree = true;
          }
        );
      };
    };

  flake.modules.nixos.discord-phoenix =
    { pkgs, ... }:
    {
      nixpkgs.overlays = [ config.flake.overlays.discord-phoenix ];

      environment.systemPackages = [
        pkgs.discord-phoenix
      ];
    };
}
