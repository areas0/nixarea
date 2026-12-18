{ lib, ... }:
{
  programs.starship = {
    enable = true;
    enableBashIntegration = true;
    enableZshIntegration = true;

    # Stylix already defines the colour palette (`palette = "base16"`), so styles
    # below name palette entries (base0d = primary, base0e = tertiary, ...) and
    # follow the wallpaper theme. Plain text on purpose: no icon glyphs, so it
    # renders identically in every terminal and font.
    settings = {
      format = lib.concatStrings [
        "$directory"
        "$git_branch"
        "$git_status"
        "$nix_shell"
        "$terraform"
        "$cmd_duration"
        "$line_break"
        "$character"
      ];

      directory = {
        style = "bold base0d";
        truncation_length = 3;
        truncation_symbol = "…/";
      };

      git_branch = {
        style = "base0e";
        format = "[$branch]($style) ";
      };

      git_status = {
        style = "base04";
        format = "([$all_status$ahead_behind]($style) )";
      };

      nix_shell = {
        style = "base0a";
        format = "[nix $state]($style) ";
      };

      terraform = {
        style = "base0e";
        format = "[tf $workspace]($style) ";
      };

      # Quiet unless a command was slow.
      cmd_duration = {
        min_time = 3000;
        style = "base03";
        format = "[$duration]($style) ";
      };

      character = {
        success_symbol = "[❯](bold base0d)";
        error_symbol = "[❯](bold base08)";
      };
    };
  };
}
