{
  pkgs,
  lib,
  noctalia-v5,
  additionalConfig,
  ...
}:
let
  noctalia = "${noctalia-v5.packages.${pkgs.stdenv.hostPlatform.system}.default}/bin/noctalia";
  awk = "${pkgs.gawk}/bin/awk";
  grep = "${pkgs.gnugrep}/bin/grep";
  coreutils = "${pkgs.coreutils}/bin";

  # noctalia saves the desktop-widget layout into its mutable state file
  # (~/.local/state/noctalia/settings.toml) whenever it reloads its config or its
  # monitor goes away and comes back. What it saves is the layout it held in
  # memory at that moment, which right after a rebuild is the *previous*
  # generation's, and that file overrides the Nix-generated config.toml. Left
  # alone, every switch would keep showing last generation's widgets (the sparkle
  # GIFs live at a new store path each time, and their sizes change).
  #
  # So after each switch: let noctalia settle on the new config, drop the saved
  # [desktop_widgets] tables, and reload so the Nix layout is what is running.
  # Repeats a few times in case noctalia saves again in between.
  #
  # Usage: reset-desktop-widgets [settings.toml]
  # NOCTALIA_RESET_NO_RELOAD=1 skips the reload (and the waits), for testing.
  resetScript = pkgs.writeShellScript "noctalia-reset-desktop-widgets" ''
    set -u
    file="''${1:-''${XDG_STATE_HOME:-$HOME/.local/state}/noctalia/settings.toml}"
    [ -f "$file" ] || exit 0

    # `noctalia msg` finds the running shell's socket from XDG_RUNTIME_DIR and
    # WAYLAND_DISPLAY, and a home-manager activation (a system service) has
    # neither, so work them out.
    export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(${coreutils}/id -u)}"
    if [ -z "''${WAYLAND_DISPLAY:-}" ]; then
      for s in "$XDG_RUNTIME_DIR"/noctalia-*.sock; do
        case "$s" in *dmenu*) continue ;; esac
        if [ -S "$s" ]; then
          d="''${s##*/noctalia-}"
          export WAYLAND_DISPLAY="''${d%.sock}"
          break
        fi
      done
    fi

    reload() {
      [ "''${NOCTALIA_RESET_NO_RELOAD:-}" = 1 ] && return 0
      if ${noctalia} msg config-reload >/dev/null 2>&1; then
        echo "noctalia: config reloaded"
      else
        echo "noctalia: not reachable, reload skipped"
      fi
      ${coreutils}/sleep 2
    }

    has_section() {
      ${grep} -qE '^[[:space:]]*\[desktop_widgets(\.|\])' "$file"
    }

    strip_section() {
      tmp="$(${coreutils}/mktemp "$file.XXXXXX")" || return 1
      ${awk} '
        /^[[:space:]]*\[/ {
          name = $0
          sub(/^[[:space:]]*\[+/, "", name)
          sub(/\].*$/, "", name)
          skip = (name == "desktop_widgets" || index(name, "desktop_widgets.") == 1)
        }
        !skip { print }
      ' "$file" > "$tmp" || { ${coreutils}/rm -f "$tmp"; return 1; }
      ${coreutils}/chmod --reference="$file" "$tmp"
      ${coreutils}/mv "$tmp" "$file"
    }

    reload
    backed=""
    for _ in 1 2 3; do
      has_section || break
      [ -n "$backed" ] || { ${coreutils}/cp -p "$file" "$file.pre-nix-widgets"; backed=1; }
      strip_section || break
      echo "noctalia: dropped the saved [desktop_widgets] layout (the Nix config owns it)"
      reload
    done
    exit 0
  '';
in
{
  # Only where the Nix config owns the desktop widgets (see default.nix).
  config = lib.mkIf (additionalConfig.theme.amoled or false) {
    home.activation.noctaliaResetDesktopWidgets = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      run ${resetScript}
    '';
  };
}
