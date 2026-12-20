{ additionalConfig, lib, ... }:
let
  niri = additionalConfig.enableNiri or false;
  # Which desktop shell the session runs: "noctalia" (default) or "dux" (Dux
  # Modular Shell, the `<host>-dux` flake outputs for trying it out).
  shell = additionalConfig.desktopShell or "noctalia";
in
{
  imports = [
    ./hyprland
  ]
  ++ lib.optionals (shell == "noctalia") [ ./noctalia-v5 ]
  ++ lib.optionals (shell == "dux") [ ./dux ]
  ++ lib.optionals niri [ ./niri ]
  # hyprsunset speaks the Hyprland-only CTM protocol and does nothing under
  # niri; on niri-enabled hosts night light comes from noctalia's [nightlight]
  # instead (works in both sessions). Under dux it is left out on purpose: DMS has
  # its own night mode, and running both stacks the two colour shifts.
  ++ lib.optionals (shell == "noctalia" && !niri) [ ./hyprsunset ];
}
