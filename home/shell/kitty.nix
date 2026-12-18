{ lib, ... }:
{
  programs.kitty = {
    enable = true;

    # Font, size and colours come from stylix, so only layout and effects live here.
    settings = {
      background_opacity = lib.mkForce "0.8";
      background_blur = lib.mkForce "32";

      # Breathing room between the text and the window edge.
      window_padding_width = "8 12";

      # Taller cells: monospace fonts pack lines tightly by default. This is a
      # percentage of the font's own line height; try values with
      #   kitty -o 'modify_font=cell_height 115%'
      # (no rebuild needed), then copy the one you like here.
      modify_font = "cell_height 120%";

      # A short fading trail behind the cursor when it jumps (kitty >= 0.37).
      # Only animates on movement, so nothing static stays lit on the OLED.
      cursor_trail = 3;
      cursor_trail_decay = "0.1 0.4";
      cursor_trail_start_threshold = 2;
    };
  };
}
