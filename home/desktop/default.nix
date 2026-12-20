{ additionalConfig, lib, ... }:
let
  # Which desktop shell the session runs: "noctalia" (default) or "dux" (Dux
  # Modular Shell, the `<host>-dux` flake outputs for trying it out). Night light
  # comes from the shell itself in both: noctalia's [nightlight] or DMS's night
  # mode.
  shell = additionalConfig.desktopShell or "noctalia";
in
{
  imports = [
    ./hyprland
  ]
  ++ lib.optionals (shell == "noctalia") [ ./noctalia-v5 ]
  ++ lib.optionals (shell == "dux") [ ./dux ];
}
