{
  pkgs,
  lib,
  noctalia-v5,
  additionalConfig,
  ...
}:
let
  toml = pkgs.formats.toml { };

  # Twinkling overlays for the wallpaper's glowing stars; see sparkles.nix.
  sparkles = import ./sparkles.nix {
    inherit pkgs lib;
    wallpaper = additionalConfig.wallpaper;
    output = "Odyssey";
  };

  # Desktop widgets sit on the Bottom layer, so they only show on an empty
  # workspace or in gaps: a deliberately tiny set, text-only (no card behind
  # them) except the media player, which hides itself when nothing is playing.
  # Positions are logical pixels on the 2560x1440 Odyssey (matched by its model
  # name, so the layout stays hidden on any other monitor) and were composed
  # for assets/oshinoko.png, whose right edge is a quiet dark band: the clock
  # and weather sit there, clear of the face and the bright sparkles. Tune with
  # `noctalia msg desktop-widgets-edit` (SUPER+.); a GUI edit is saved to
  # settings.toml and then takes precedence over this layout.
  desktopWidgets = {
    enabled = true;
    schema_version = 2;
    widget_order = sparkles.order ++ [
      "clock_main"
      "weather_main"
      "media_main"
    ];

    widget = sparkles.widgets // {
      clock_main = {
        type = "clock";
        output = "Odyssey";
        cx = 2290.0;
        cy = 440.0;
        settings = {
          clock_style = "digital";
          format = "{:%H:%M}";
          center_text = true;
          background = false;
          color = "on_surface";
          shadow = true;
        };
      };

      weather_main = {
        type = "weather";
        output = "Odyssey";
        cx = 2290.0;
        cy = 570.0;
        settings = {
          background = false;
          color = "on_surface_variant";
          shadow = true;
        };
      };

      media_main = {
        type = "media_player";
        output = "Odyssey";
        cx = 2290.0;
        cy = 720.0;
        settings = {
          layout = "horizontal";
          hide_when_no_media = true;
          background_opacity = 0.7;
        };
      };
    };
  };

  # V5 picks/cycles wallpapers from a directory (single-file paths land in their
  # own store path, so dirOf would just return /nix/store). Point at the repo
  # assets dir so the whole tree gets copied as one store path.
  wallpaperDir = "${../../../assets}";

  config = {
    # v5.0.0-beta.3 moved ui_scale out of [shell] into a dedicated [accessibility]
    # block; the old shell.ui_scale key is no longer read.
    accessibility.ui_scale = 1.0;

    shell = {
      polkit_agent = true;
      # v5 replaced the old attach_*/background_blur panel booleans with a
      # transparency mode + per-panel placement. "glass" is the translucent
      # (formerly background_blur) look; "attached" docks the panels to the bar.
      panel = {
        transparency_mode = "glass";
        control_center_placement = "attached";
        wallpaper_placement = "attached";
      };

      # Clipboard manager (toggled with $mod+C via the Hyprland `clipboard` IPC
      # bind). History is persisted encrypted under the master key from the
      # secret-service (libsecret) — the default [storage] key source, new in
      # v5.0.0-beta.4, so no explicit key config is needed.
      clipboard_enabled = true;
      # beta.8 added clipboard re-offering: when the app owning a Wayland
      # selection exits, the shell claims the selection back so the item stays
      # pasteable. Upstream defaults this on and excludes apps advertising
      # x-kde-passwordManagerHint, but 1Password is in use here and a manager
      # that clears the clipboard by quitting is indistinguishable from any
      # other app closing — so opt out rather than risk a resurrected secret.
      clipboard_keep_from_closed_apps = false;

      # beta.4: the session panel can render each action's keyboard shortcut.
      session.show_shortcuts = true;

      # beta.9: surface a result's desktop actions (e.g. "New window") in the
      # launcher instead of only the default activation.
      launcher.show_app_actions = true;

      # Where the screenshot binds in hyprland.lua save to (the directory used
      # before they moved to noctalia). Region capture freezes the screen and
      # copies to the clipboard by default.
      screenshot.directory = "~/Pictures/Screenshots";
    };

    theme = {
      mode = "dark";
      source = "wallpaper";
      wallpaper_scheme = "m3-tonal-spot";
      # beta.8: anchor dark surfaces to true black. Mirrors the host's `amoled`
      # theme knob, which does the same thing to base00 in lib/matugen.nix, so
      # the shell's own palette doesn't drift from every stylix-themed app.
      pure_black_dark = additionalConfig.theme.amoled or false;
    };

    wallpaper = {
      enabled = true;
      directory = wallpaperDir;
      fill_mode = "crop";
    };

    # v5 backdrop: dim + blur the desktop behind open panels.
    backdrop = {
      enabled = true;
      blur_intensity = 0.5;
      tint_intensity = 0.3;
    };

    notification = {
      enable_daemon = true;
      layer = "top";
      background_opacity = 0.8;
    };

    osd = {
      position = "top_right";
      # beta.8 split the OSD into per-kind toggles. Only lock_keys is turned
      # off: no bar widget consumes Caps/Num/Scroll state, and disabling it
      # stops the shell polling for it entirely.
      kinds.lock_keys = false;
    };

    # beta.8 moved the control-center calendar tab out of [calendar] (which
    # still gates actual event fetching, and stays off) into its own block.
    control_center.calendar.show_week_numbers = true;

    weather = {
      enabled = true;
      # beta.4: animated weather effects (rain/snow/etc.) overlaid on the widget.
      effects = true;
      unit = "celsius";
      refresh_minutes = 30;
    };

    # v5 split "where am I" out of weather into a shared [location] block that
    # also feeds night light and theme auto mode. The custom schedule mirrors
    # the old hyprsunset profiles (identity at 7:30, warm at 23:00).
    location = {
      address = "Paris";
      custom_schedule = true;
      sunset = "23:00";
      sunrise = "07:30";
    };

    # Replaces hyprsunset (Hyprland-only CTM protocol, dead under niri).
    # Same 5000K night temperature as the old hyprsunset profile.
    nightlight = {
      enabled = true;
      temperature_night = 5000;
    };

    system.monitor.enabled = true;

    # v5 added a dedicated lock screen with a blurred desktop snapshot as the
    # background — paired with the idle lock below.
    lockscreen = {
      enabled = true;
      blurred_desktop = true;
      blur_intensity = 0.5;
      tint_intensity = 0.3;
    };

    idle.behavior = {
      lock = {
        timeout = 180;
        # v5.0.0-beta.3 replaced the idle IPC command strings with an `action` enum
        # (lock | screen_off | suspend | lock_and_suspend | command). The old
        # command/resume_command fields are read only when action = "command".
        action = "lock";
        enabled = true;
      };
      screen-off = {
        timeout = 360;
        # `screen_off` handles dpms-off plus resume-on-activity; no resume command.
        action = "screen_off";
        # beta.9: once locked, re-arm screen-off at a shorter timeout instead of
        # waiting out the rest of the original 360s countdown from before lock.
        locked_timeout = 30;
      };
    };

    bar.main = {
      position = "top";
      thickness = 34;
      radius = 12;
      # v5 renamed the bar margins: margin_h -> margin_ends (inset from each end),
      # margin_v -> margin_edge (distance from the screen edge).
      margin_ends = 180;
      margin_edge = 10;
      padding = 14;
      widget_spacing = 6;
      scale = 1.2;
      shadow = true;
      reserve_space = true;
      background_opacity = 0.6;
      capsule = true;
      capsule_opacity = 0.8;

      start = [
        "control-center"
        "workspaces"
        "media"
      ];
      center = [
        "weather"
        "clock"
      ];
      end = [
        # Performance monitors, sampled per [system.monitor]'s poll intervals.
        "cpu"
        "ram"
        "gpu_usage"
        "gpu_vram_used"
        "tray"
        "notifications"
        "network"
        "bluetooth"
        "volume"
        "session"
      ];

      # beta.8 replaced the dead zone's flat `command`/`right_command`/… string
      # fields with an [.actions] table keyed by gesture, taking the same verbs
      # as `noctalia msg`. With margin_ends = 180 the empty bar stretch is large,
      # so give it the launcher on left-click; right-click already defaults to
      # the control center.
      dead_zone.actions.left = "panel-toggle launcher";
    };

    # "cpu"/"ram" are built-in sysmon aliases (stat preset, gauge + value by
    # default). gpu_usage/gpu_vram_used have no alias, so declare them as
    # sysmon instances of their own — gpu_vram_used is new in beta.9.
    widget.gpu_usage.type = "sysmon";
    widget.gpu_usage.stat = "gpu_usage";
    widget.gpu_vram_used.type = "sysmon";
    widget.gpu_vram_used.stat = "gpu_vram_used";
  }
  # The layout above is composed for the personal (AMOLED) wallpaper only.
  // lib.optionalAttrs (additionalConfig.theme.amoled or false) {
    desktop_widgets = desktopWidgets;
  };
in
{
  # burn-in: timer that flips the bar between top and bottom to spread OLED wear.
  # reset-desktop-widgets: keeps noctalia's saved layout from shadowing this config.
  imports = [
    ./burn-in.nix
    ./reset-desktop-widgets.nix
  ];

  home.packages = [
    noctalia-v5.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];

  xdg.configFile."noctalia/config.toml".source = toml.generate "noctalia-config.toml" config;
}
