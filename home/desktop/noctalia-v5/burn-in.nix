{ pkgs, noctalia-v5, ... }:
let
  noctalia = "${noctalia-v5.packages.${pkgs.stdenv.hostPlatform.system}.default}/bin/noctalia";
  # Absolute path to the system hyprctl: it has to match the running compositor
  # (programs.hyprland.package), and a user unit has no useful PATH.
  hyprctl = "/run/current-system/sw/bin/hyprctl";
  jq = "${pkgs.jq}/bin/jq";
  tr = "${pkgs.coreutils}/bin/tr";

  # Flips the bar between the top and bottom edge so its static, bright widgets
  # never sit on the same OLED pixels for hours. `config-set` persists to
  # ~/.local/state/noctalia/settings.toml, the same file the GUI writes, so a
  # manual move and the timer share one source of truth (and the position
  # survives a restart).
  toggleBarPosition = pkgs.writeShellScript "noctalia-toggle-bar-position" ''
    set -eu -o pipefail

    # Only worth doing when the Odyssey OLED is connected: the same unit runs on
    # the laptops, where it must stay a no-op.
    oled=$(${hyprctl} monitors -j | ${jq} '[.[] | select(.description | test("Odyssey"))] | length')
    [ "$oled" -gt 0 ] || exit 0

    # Don't shuffle the layout under a fullscreen window (the bar reserves
    # space, so flipping it re-tiles everything). The next tick will retry.
    fullscreen=$(${hyprctl} clients -j | ${jq} '[.[] | select(.fullscreen != 0)] | length')
    [ "$fullscreen" -eq 0 ] || exit 0

    # config-get prints the TOML value quoted, e.g. 'bottom'.
    current=$(${noctalia} msg config-get bar.main.position | ${tr} -d "'\"")
    if [ "$current" = top ]; then
      next=bottom
    else
      next=top
    fi

    ${noctalia} msg config-set bar.main.position "'$next'"
  '';
in
{
  systemd.user.services.noctalia-toggle-bar-position = {
    Unit = {
      Description = "Flip the noctalia bar between top and bottom (OLED burn-in)";
      After = [ "graphical-session.target" ];
    };
    Service = {
      Type = "oneshot";
      ExecStart = "${toggleBarPosition}";
    };
  };

  systemd.user.timers.noctalia-toggle-bar-position = {
    Unit.Description = "Periodically flip the noctalia bar position";
    Timer = {
      OnActiveSec = "30m";
      OnUnitActiveSec = "30m";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
