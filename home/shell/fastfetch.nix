{ config, lib, ... }:
let
  # Stylix has no fastfetch target, so colours come straight from its palette.
  # fastfetch takes truecolor as an SGR sequence ("38;2;R;G;B").
  c = config.lib.stylix.colors;
  rgb = name: "38;2;${c."${name}-rgb-r"};${c."${name}-rgb-g"};${c."${name}-rgb-b"}";
  primary = rgb "base0D";
  tertiary = rgb "base0E";
in
{
  programs.fastfetch = {
    enable = true;

    settings = {
      # The NixOS logo draws with six colour slots (not two), and any slot left
      # unset keeps its default blue/cyan, so set them all for a one-tone logo.
      logo.color = lib.genAttrs (map toString (lib.range 1 6)) (_: primary);

      display = {
        separator = "  ";
        color = {
          keys = primary;
          title = tertiary;
        };
      };

      # Only what is worth a glance; the defaults list a lot more.
      modules = [
        "title"
        "separator"
        "os"
        "kernel"
        "uptime"
        "packages"
        "shell"
        "wm"
        "terminal"
        "cpu"
        "gpu"
        "memory"
        "disk"
      ];
    };
  };
}
