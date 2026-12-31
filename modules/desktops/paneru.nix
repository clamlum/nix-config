{ inputs, ... }:
{
  flake.modules.darwin.paneru =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      patchPaneru =
        pkg:
        pkg.overrideAttrs (old: {
          patches = (old.patches or [ ]) ++ [
            ../../resources/paneru/swap-scroll-axes.patch
          ];
        });
      basePaneru = inputs.paneru.packages.${pkgs.stdenv.hostPlatform.system}.default;
      patchedPaneru = (patchPaneru basePaneru) // {
        # Re-apply patches when paneru's darwin module calls `package.override { enableLua = ...; }`.
        override = args: patchPaneru (basePaneru.override args);
      };

      # Copy the Nix-built paneru binary to a stable path and sign it with a
      # persistent self-signed Code Signing certificate in System.keychain so
      # macOS TCC preserves Accessibility permissions across Nix updates.
      paneruBin = "/usr/local/bin/paneru";
      paneruStamp = "/usr/local/bin/.paneru.store-path";
      paneruCert = "paneru-cert";
      paneruIdentifier = "com.github.karinushka.paneru";
      paneruSrc = "${config.services.paneru.finalPackage}/bin/paneru";
      primaryUser = config.system.primaryUser;
    in
    {
      imports = [
        inputs.paneru.darwinModules.paneru
      ];

      launchd.user.agents.paneru.serviceConfig.Program = lib.mkIf config.services.paneru.enable (
        lib.mkForce paneruBin
      );

      system.activationScripts.userLaunchd.text = lib.mkIf config.services.paneru.enable (
        lib.mkMerge [
          (lib.mkBefore ''
            # Install and sign paneru at a stable path before user launchd loads it.
            _paneru_uid=$(id -u -- ${lib.escapeShellArg primaryUser})
            _paneru_old_pid=$(/bin/launchctl print "gui/''${_paneru_uid}/${paneruIdentifier}" 2>/dev/null | /usr/bin/awk '/^[[:space:]]*pid = / && !done { print $3; done = 1 }' || true)
            _paneru_updated=0

            _paneru_identities=$(/usr/bin/security find-identity -v -p codesigning /Library/Keychains/System.keychain 2>/dev/null || true)
            _paneru_has_cert=0
            if [[ "$_paneru_identities" == *'"${paneruCert}"'* ]]; then
              _paneru_has_cert=1
            fi

            _paneru_needs_install=0
            if [[ ! -x "${paneruBin}" ]] || [[ ! -f "${paneruStamp}" ]] || [[ "$(cat "${paneruStamp}" 2>/dev/null || true)" != "${paneruSrc}" ]]; then
              _paneru_needs_install=1
            elif [[ "$_paneru_has_cert" -eq 1 ]]; then
              _paneru_sig_info=$(/usr/bin/codesign -dv "${paneruBin}" 2>&1 || true)
              if [[ "$_paneru_sig_info" != *"Authority=${paneruCert}"* ]]; then
                _paneru_needs_install=1
              fi
            fi

            if [[ "$_paneru_needs_install" -eq 1 ]]; then
              echo "installing signed paneru binary at ${paneruBin}..." >&2
              mkdir -p "$(dirname "${paneruBin}")"
              install -m 0755 "${paneruSrc}" "${paneruBin}.tmp"
              if [[ "$_paneru_has_cert" -eq 1 ]]; then
                /usr/bin/codesign --force --sign "${paneruCert}" --keychain /Library/Keychains/System.keychain --identifier "${paneruIdentifier}" "${paneruBin}.tmp"
              else
                printf >&2 'warning: code-signing identity "%s" not found in /Library/Keychains/System.keychain; falling back to ad-hoc signature\n' "${paneruCert}"
                /usr/bin/codesign --force --sign - --identifier "${paneruIdentifier}" "${paneruBin}.tmp"
              fi
              mv -f "${paneruBin}.tmp" "${paneruBin}"
              printf '%s\n' "${paneruSrc}" > "${paneruStamp}"
              _paneru_updated=1
            fi
          '')
          (lib.mkAfter ''
            # If the paneru binary changed but the launchd plist didn't, kickstart
            # the user agent so it switches to the newly signed binary.
            if [[ "''${_paneru_updated:-0}" -eq 1 ]]; then
              _paneru_new_pid=$(/bin/launchctl print "gui/''${_paneru_uid}/${paneruIdentifier}" 2>/dev/null | /usr/bin/awk '/^[[:space:]]*pid = / && !done { print $3; done = 1 }' || true)
              if [[ "$_paneru_new_pid" == "$_paneru_old_pid" ]] && /bin/launchctl print "gui/''${_paneru_uid}/${paneruIdentifier}" >/dev/null 2>&1; then
                echo "restarting user service ${paneruIdentifier} after binary update..." >&2
                /bin/launchctl kickstart -k "gui/''${_paneru_uid}/${paneruIdentifier}" || true
              fi
            fi
          '')
        ]
      );

      services.paneru = {
        enable = true;
        package = patchedPaneru;

        settings = {
          # Mirrors resources/mango/config.conf, using `alt` (Option) as the primary
          # WM modifier on macOS so native Cmd shortcuts (Cmd+F, Cmd+N, Cmd+1..9,
          # Cmd+Left/Right, etc.) keep working in apps.
          options = {
            menubar_height = 0;
            focus_follows_mouse = true;
            mouse_follows_focus = true;
            preset_column_widths = [
              0.5
              1.0
            ];
            auto_center = false;
            animation_speed = 15.0;
            window_resize_step = 0.05;
            virtual_workspace_animations = false;
            create_virtual_workspace_automatically = true;
          };

          padding = {
            top = 0;
            bottom = 0;
            left = 0;
            right = 0;
          };

          windows.rio = {
            title = ".*";
            bundle_id = "com.raphaelamorim.rio";
            width = 0.5;
          };

          swipe = {
            continuous = false;
            # Raises the vertical swipe threshold from ~8.6% to 30% of trackpad
            # height to avoid mid-swipe double-fires when AX window moves stall
            # past vertical_swipe_gesture's 150ms timeout. Does not affect
            # horizontal paging or scroll-wheel stepping.
            sensitivity = 0.1;
            gesture = {
              fingers_count = 3;
              direction = "Reversed";
              vertical = true;
              paging = true;
              page_distance_cm = 2.0;
              haptics = true;
            };
            scroll = {
              modifier = "alt";
              vertical_modifier = "shift";
              window_step = true;
            };
          };

          # Experimental in Paneru (disabled by default); uncomment if you want
          # mango's active border (#6c8aff, 1px).
          # decorations.active.border = {
          #   enabled = true;
          #   color = "#6c8aff";
          #   width = 1.0;
          # };

          bindings = {
            # ---------- Navigation ----------
            overview = "alt - m";

            window_focus_west = "alt - leftarrow";
            window_focus_east = "alt - rightarrow";

            window_virtual_north = "alt - uparrow";
            window_virtual_south = "alt - downarrow";

            window_virtualnum_1 = "alt - 1";
            window_virtualnum_2 = "alt - 2";
            window_virtualnum_3 = "alt - 3";
            window_virtualnum_4 = "alt - 4";
            window_virtualnum_5 = "alt - 5";
            window_virtualnum_6 = "alt - 6";
            window_virtualnum_7 = "alt - 7";
            window_virtualnum_8 = "alt - 8";
            window_virtualnum_9 = "alt - 9";

            mouse_nextdisplay = [
              "alt + shift - leftarrow"
              "alt + shift - rightarrow"
            ];

            # ---------- Moving windows ----------
            window_swap_west = "cmd + alt - leftarrow";
            window_swap_east = "cmd + alt - rightarrow";

            window_nextdisplay = [
              "alt + shift + ctrl - leftarrow"
              "alt + shift + ctrl - rightarrow"
            ];

            window_virtualmove_north = "alt + shift - uparrow";
            window_virtualmove_south = "alt + shift - downarrow";

            window_virtualmovenum_1 = "alt + shift - 1";
            window_virtualmovenum_2 = "alt + shift - 2";
            window_virtualmovenum_3 = "alt + shift - 3";
            window_virtualmovenum_4 = "alt + shift - 4";
            window_virtualmovenum_5 = "alt + shift - 5";
            window_virtualmovenum_6 = "alt + shift - 6";
            window_virtualmovenum_7 = "alt + shift - 7";
            window_virtualmovenum_8 = "alt + shift - 8";
            window_virtualmovenum_9 = "alt + shift - 9";

            # ---------- Resizing / state ----------
            window_resize = "alt - f";
            window_fullwidth = "alt + shift - f";
            window_step_shrink = "alt - minus";
            window_step_grow = "alt - equal";
            window_vertical_step_shrink = "alt + shift - minus";
            window_vertical_step_grow = "alt + shift - equal";
            window_manage = "alt - n";

            # ---------- Session ----------
            quit = "alt + shift - m";
            restart = "alt + shift - r";
          };
        };
      };
    };
}
