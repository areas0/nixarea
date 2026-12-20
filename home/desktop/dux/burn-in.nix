{ pkgs, ... }:
let
  # The system dms (from programs.dux-shell) and hyprctl: they must match the
  # running shell and compositor, and a user unit has no useful PATH.
  dms = "/run/current-system/sw/bin/dms";
  hyprctl = "/run/current-system/sw/bin/hyprctl";
  jq = "${pkgs.jq}/bin/jq";

  # The noctalia version of this (../noctalia-v5/burn-in.nix) edits a config key;
  # DMS has a runtime IPC for it: `dms ipc call bar setPosition <selector>
  # <value> <position>` and `getPosition`. Untested against a running DMS: the
  # getPosition output format is not documented, so anything that is not
  # recognisably "top" or "bottom" leaves the bar alone. Only bar index 0 is
  # flipped, and whether a runtime change survives a restart is unknown.
  toggleBarPosition = pkgs.writeShellScript "dux-toggle-bar-position" ''
    set -eu -o pipefail

    # Only worth doing when the Odyssey OLED is connected.
    oled=$(${hyprctl} monitors -j | ${jq} '[.[] | select(.description | test("Odyssey"))] | length')
    [ "$oled" -gt 0 ] || exit 0

    # Don't shuffle the layout under a fullscreen window.
    fullscreen=$(${hyprctl} clients -j | ${jq} '[.[] | select(.fullscreen != 0)] | length')
    [ "$fullscreen" -eq 0 ] || exit 0

    current=$(${dms} ipc call bar getPosition index 0 2>/dev/null || true)
    case "$current" in
      *top*) next=bottom ;;
      *bottom*) next=top ;;
      *) echo "dux bar position not recognised: $current" >&2; exit 0 ;;
    esac

    ${dms} ipc call bar setPosition index 0 "$next"
  '';
in
{
  systemd.user.services.dux-toggle-bar-position = {
    Unit = {
      Description = "Flip the DMS bar between top and bottom (OLED burn-in)";
      After = [ "graphical-session.target" ];
    };
    Service = {
      Type = "oneshot";
      ExecStart = "${toggleBarPosition}";
    };
  };

  systemd.user.timers.dux-toggle-bar-position = {
    Unit.Description = "Periodically flip the DMS bar position";
    Timer = {
      OnActiveSec = "30m";
      OnUnitActiveSec = "30m";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
