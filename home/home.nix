# Desktop-only additions on top of the shared CLI profile (see cli.nix).
{
  pkgs,
  pkgs-unstable,
  ...
}:

let
  matugen-wrapped = pkgs.writeShellScriptBin "matugen" ''
    args=()
    has_index=false
    for arg in "$@"; do
      [[ "$arg" == "--source-color-index" ]] && has_index=true
      args+=("$arg")
      if [[ "$arg" == "image" ]] && ! $has_index; then
        args+=("--source-color-index" "0")
        has_index=true
      fi
    done
    exec ${pkgs-unstable.matugen}/bin/matugen "''${args[@]}"
  '';
in
{
  imports = [ ./cli.nix ];

  home.packages = [
    pkgs-unstable.pritunl-client
    pkgs.wl-clipboard

    pkgs.slack

    # Media / Sound
    pkgs.vlc
    pkgs.pavucontrol
    pkgs.easyeffects
    pkgs.pwvucontrol
    pkgs-unstable.jellyfin-media-player
    pkgs.fladder

    # Browsers (Zen is managed via programs.zen-browser)

    # File manager
    pkgs.thunar
    pkgs.thunar-archive-plugin
    pkgs.kdePackages.ark

    # 1Password
    pkgs._1password-gui

    # Terminals / Editors
    pkgs-unstable.warp-terminal
    pkgs-unstable.code-cursor

    # Wayland utilities
    pkgs.wlr-randr
    pkgs.grim
    pkgs.slurp
    pkgs.brightnessctl
    pkgs.playerctl
    pkgs.cliphist
    pkgs.wtype

    matugen-wrapped

    # Proton apps
    pkgs-unstable.protonmail-desktop
    pkgs-unstable.proton-vpn

    pkgs-unstable.openhue-cli

    pkgs-unstable.galaxy-buds-client
  ];

  home.sessionVariables.BROWSER = "zen-beta";

  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "x-scheme-handler/http" = "zen-beta.desktop";
      "x-scheme-handler/https" = "zen-beta.desktop";
      "x-scheme-handler/about" = "zen-beta.desktop";
      "x-scheme-handler/unknown" = "zen-beta.desktop";
      "text/html" = "zen-beta.desktop";
      "application/xhtml+xml" = "zen-beta.desktop";
    };
  };
}
