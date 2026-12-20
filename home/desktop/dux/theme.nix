{
  pkgs,
  lib,
  noctalia-v5,
  additionalConfig,
  ...
}:
let
  # The system dms (from programs.dux-shell): it has to match the running shell.
  dms = "/run/current-system/sw/bin/dms";
  wallpaper = additionalConfig.wallpaper;
  noctalia = noctalia-v5.packages.${pkgs.stdenv.hostPlatform.system}.default;

  # --- The palette: noctalia's own ------------------------------------------
  # DMS themes itself from the wallpaper with matugen, which came out pinker
  # than noctalia (saturated tertiary, purple-tinted surfaces) even with the
  # same scheme family. So instead of approximating, DMS is given noctalia's
  # exact palette as a static custom theme: generated at build time by
  # `noctalia theme`, with the scheme and pure-black option the noctalia config
  # uses (home/desktop/noctalia-v5/default.nix: wallpaper_scheme, pure_black_dark).
  # The wallpaper is fixed in Nix, so a static theme loses nothing.
  noctaliaScheme = "m3-tonal-spot"; # keep in sync with wallpaper_scheme there
  pureBlack = additionalConfig.theme.amoled or false;

  noctaliaPalette =
    pkgs.runCommand "noctalia-palette.json"
      {
        nativeBuildInputs = [ noctalia ];
      }
      ''
        noctalia theme ${wallpaper} --scheme ${noctaliaScheme} --both \
          ${lib.optionalString pureBlack "--pure-black"} -o $out
      '';
  palette = builtins.fromJSON (builtins.readFile noctaliaPalette);

  # Material You tokens (snake_case, from noctalia) -> DMS custom-theme keys
  # (camelCase). DMS's docs list a "required" set that contradicts their own
  # examples, so everything it can derive is set explicitly too: a value that is
  # set is used as is, never adjusted. `tertiary` itself is not a DMS key.
  variant = v: {
    name = "Noctalia";
    primary = v.primary;
    primaryText = v.on_primary;
    primaryContainer = v.primary_container;
    secondary = v.secondary;
    surfaceTint = v.surface_tint;
    surface = v.surface;
    surfaceText = v.on_surface;
    surfaceVariant = v.surface_variant;
    surfaceVariantText = v.on_surface_variant;
    surfaceContainerLowest = v.surface_container_lowest;
    surfaceContainerLow = v.surface_container_low;
    surfaceContainer = v.surface_container;
    surfaceContainerHigh = v.surface_container_high;
    surfaceContainerHighest = v.surface_container_highest;
    background = v.background;
    backgroundText = v.on_background;
    outline = v.outline;

    surfaceBright = v.surface_bright;
    surfaceDim = v.surface_dim;
    outlineVariant = v.outline_variant;
    secondaryContainer = v.secondary_container;
    tertiaryContainer = v.tertiary_container;
    onPrimaryContainer = v.on_primary_container;
    onSecondaryContainer = v.on_secondary_container;
    onTertiaryContainer = v.on_tertiary_container;
    inverseSurface = v.inverse_surface;
    inverseOnSurface = v.inverse_on_surface;
    error = v.error;

    # How DMS themes the apps it handles (GTK, Qt, terminals) from this palette.
    matugen_type = "scheme-tonal-spot";
  };

  themeFile = pkgs.writeText "noctalia-dms-theme.json" (
    builtins.toJSON {
      dark = variant palette.dark;
      light = variant palette.light;
    }
  );

  # --- What gets pushed into DMS over its IPC ---------------------------------
  # The nixpkgs module has no settings option, so these are applied once the
  # shell is up. Only keys whose names were confirmed are listed: DMS 2.1's docs
  # have no settings key reference, so a guessed key would be a silent no-op.
  # To add one (idle, night light, weather, clock, fonts, bar layout): set it in
  # DMS's settings once, read the real key from `dms ipc call settings dump`,
  # and add it here.
  settings = {
    matugenScheme = "scheme-tonal-spot";
    matugenContrast = 0;
    currentThemeName = "custom";
    customThemeFile = "${themeFile}";
  };

  # Night mode is session state, not a setting, so it has its own IPC. noctalia's
  # night light was 5000K (nightlight.temperature_night in its config); DMS's own
  # default is 4500K. DMS 2.1 has no IPC for the schedule (night mode automation,
  # start and end times): set that once in its settings and it is kept.
  nightTemperature = 5000;

  # `settings set` takes a string raw (JSON quotes would be stored as characters)
  # and a number as a number; `settings get` prints JSON.
  rawOf = v: if builtins.isString v then v else builtins.toJSON v;
  settingLines = lib.concatStringsSep "\n" (
    lib.mapAttrsToList (
      key: v: "setting ${key} ${lib.escapeShellArg (rawOf v)} ${lib.escapeShellArg (builtins.toJSON v)}"
    ) settings
  );

  applyTheme = pkgs.writeShellScript "dux-apply-theme" ''
    set -u
    dms="''${DUX_DMS:-${dms}}" # DUX_DMS: a stand-in for testing without a shell
    run() {
      if [ "''${DUX_APPLY_DRY_RUN:-}" = 1 ]; then echo "would run: $*"; else "$@"; fi
    }

    # The shell is "ready" once its IPC answers; wait a little for it.
    ready=""
    for _ in $(seq 1 "''${DUX_APPLY_WAIT:-60}"); do
      if current=$("$dms" ipc call wallpaper get 2>/dev/null); then
        ready=1
        break
      fi
      sleep 1
    done
    # `current` is assigned even when the call fails, so it cannot tell.
    [ -n "$ready" ] || { echo "dms did not answer in time" >&2; exit 1; }

    # Only touch what differs: every change makes DMS rebuild its theme.
    setting() {
      key="$1"; value="$2"; shown="$3"
      if [ "$("$dms" ipc call settings get "$key" 2>/dev/null)" = "$shown" ]; then
        echo "$key already $value"
      else
        run "$dms" ipc call settings set "$key" "$value"
      fi
    }
    ${settingLines}

    if [ "$("$dms" ipc call night getTargetTemp 2>/dev/null)" = "${toString nightTemperature}" ]; then
      echo "night temperature already ${toString nightTemperature}K"
    else
      run "$dms" ipc call night setTargetTemp ${toString nightTemperature}
    fi

    # Last, so the theme is rebuilt once, with the settings above.
    if [ "$current" = "${wallpaper}" ]; then
      echo "wallpaper already ${wallpaper}"
    else
      run "$dms" ipc call wallpaper set "${wallpaper}"
    fi
  '';
in
{
  systemd.user.services.dux-theme = {
    Unit = {
      Description = "Apply the Nix wallpaper and noctalia palette to DMS";
      After = [ "dms.service" ];
      Wants = [ "dms.service" ];
    };
    Service = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${applyTheme}";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
