{ pkgs, ... }:
{
  # Dux Modular Shell itself comes from the NixOS module (modules/dux-shell.nix,
  # programs.dux-shell), which also starts dms.service with the graphical
  # session. This is the home side of that trial.
  imports = [
    ./burn-in.nix
    ./theme.nix
    ./plugins.nix
    ./idle.nix
  ];

  home.packages = [
    # notify-send: the Hyprland effect toggles report through it, and DMS's
    # notification daemon shows it.
    pkgs.libnotify
  ];
}
