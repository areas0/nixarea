{
  pkgs,
  lib,
  wallpaper,
  output,
}:
# A constant, slowly varying glow on the wallpaper's sparkles, laid over it as
# noctalia `sticker` desktop widgets. sparkles.py cuts each sparkle out of the
# wallpaper at build time and writes one looping GIF per sparkle: the sparkle's
# own pixels dim and brighten smoothly (never switching off), inside a soft halo
# that swells with the brightness (an opaque patch of the wallpaper with light
# screened in, since GIF cannot do soft transparency). Every sparkle has its own
# period and phase, so they drift in and out of step. The base wallpaper is
# untouched; at the loop's dim point the overlay is almost the original image.
#
# The seeds are screen coordinates on a 2560x1440 output showing the wallpaper
# with fill_mode = "crop" (what noctalia's wallpaper does), picked by hand for
# assets/oshinoko.png. A different wallpaper needs a new list.
#
# Tuning (per seed; defaults in sparkles.py):
#   period     loop length in ms          dim / whiten  depth of the breathing
#   phase      0..1 offset into the loop  halo (radius px, 0 = none) / halo_gain
#   frame_ms   ms per frame: raising it cuts GPU memory (every frame is a
#              texture) at the cost of a coarser animation
#   reach      false keeps a sparkle to its bright core; by default teal and
#              orange follow thin spikes out to their faded tips (white never does)
#
# Left out on purpose: the dim orange star top-right (not glowing), and the
# remaining white rays through the face, which are tangled with the skin
# highlights (the white colour test cannot separate them).
let
  python = pkgs.python3.withPackages (ps: [
    ps.pillow
    ps.numpy
    ps.scipy
  ]);

  seed =
    name: kind: x: y: extra:
    {
      inherit
        name
        kind
        x
        y
        ;
    }
    // extra;

  coreSeeds = [
    (seed "teal-top-left" "teal" 623 253 {
      period = 3200;
      phase = 0.0;
      halo = 12;
      frame_ms = 120;
    })
    (seed "teal-top-big" "teal" 1626 323 {
      period = 5200;
      phase = 0.35;
      halo = 10;
      grow = 0.03;
      frame_ms = 160;
    })
    (seed "teal-right" "teal" 1683 997 {
      period = 3600;
      phase = 0.6;
      halo = 12;
    })
    (seed "teal-left-edge" "teal" 49 1079 {
      period = 4400;
      phase = 0.15;
      halo = 10;
    })
    (seed "white-right" "white" 2264 865 {
      period = 2800;
      phase = 0.8;
      halo = 8;
    })
    (seed "orange-big" "orange" 2292 1234 {
      period = 4000;
      phase = 0.25;
      halo = 14;
      whiten = 0.2;
      grow = 0.03;
      frame_ms = 130;
    })
    (seed "star-bottom-left" "white" 120 1331 {
      period = 4800;
      phase = 0.5;
      halo = 12;
      grow = 0.03;
      frame_ms = 120;
    })
    (seed "spark-1" "white" 2419 666 {
      period = 2400;
      phase = 0.1;
      halo = 5;
      dim = 0.35;
    })
    (seed "spark-2" "white" 2072 1180 {
      period = 3000;
      phase = 0.45;
      halo = 6;
    })
    (seed "spark-3" "white" 1856 1403 {
      period = 3400;
      phase = 0.7;
      halo = 5;
    })
  ];

  # More of the wallpaper: the starbursts in the eyes, the blue sphere, the star
  # by the clock, more teal streaks, the pink and violet glows, small sparkles
  # and the two light slashes by the face. A group so it can be switched off in
  # one place (it roughly doubles the GPU texture memory and the animation work).
  withExtras = true;

  extraSeeds = [
    (seed "eye-left" "white" 635 902 {
      r = 75;
      period = 3300;
      phase = 0.2;
      dim = 0.06;
      whiten = 0.0;
      grow = 0.07;
      halo = 16;
      halo_gain = 0.85;
      frame_ms = 100;
      copy_blur = 0;
    })
    (seed "eye-right" "white" 1035 654 {
      r = 80;
      period = 3900;
      phase = 0.55;
      dim = 0.06;
      whiten = 0.0;
      grow = 0.07;
      halo = 16;
      halo_gain = 0.85;
      frame_ms = 100;
      copy_blur = 0;
    })
    (seed "blue-sphere" "blue" 2503 268 {
      r = 70;
      period = 4200;
      phase = 0.3;
      dim = 0.2;
      whiten = 0.3;
      grow = 0.04;
      halo = 22;
      halo_gain = 0.7;
      frame_ms = 120;
    })
    (seed "star-top-right" "white" 2313 386 {
      r = 70;
      period = 4600;
      phase = 0.75;
      grow = 0.08;
      halo = 12;
      halo_gain = 0.45;
      frame_ms = 120;
    })
    (seed "teal-right-edge" "teal" 2446 1003 {
      period = 3900;
      phase = 0.4;
      halo = 12;
      frame_ms = 120;
    })
    (seed "teal-streak" "teal" 1518 671 {
      r = 160;
      period = 3500;
      phase = 0.9;
      halo = 10;
      frame_ms = 120;
    })
    (seed "teal-arm" "teal" 1893 392 {
      r = 150;
      period = 4100;
      phase = 0.05;
      halo = 10;
      frame_ms = 120;
    })
    (seed "teal-small" "teal" 846 1316 {
      r = 60;
      period = 2700;
      phase = 0.6;
      halo = 6;
      grow = 0.12;
    })
    (seed "pink-a" "pink" 2066 399 {
      r = 50;
      period = 3100;
      phase = 0.15;
      halo = 14;
      whiten = 0.3;
    })
    (seed "pink-b" "pink" 1466 1367 {
      r = 60;
      period = 3800;
      phase = 0.5;
      halo = 14;
      whiten = 0.3;
    })
    (seed "pink-c" "pink" 626 28 {
      r = 50;
      period = 3400;
      phase = 0.8;
      halo = 12;
      whiten = 0.3;
    })
    (seed "violet-a" "violet" 1952 589 {
      r = 80;
      period = 4500;
      phase = 0.2;
      halo = 14;
      whiten = 0.35;
      frame_ms = 120;
    })
    (seed "violet-b" "violet" 2000 68 {
      r = 45;
      period = 3700;
      phase = 0.65;
      halo = 12;
      whiten = 0.35;
    })
    (seed "violet-c" "violet" 2465 847 {
      r = 45;
      period = 4000;
      phase = 0.35;
      halo = 12;
      whiten = 0.35;
    })
    (seed "violet-d" "violet" 1632 713 {
      r = 40;
      period = 3300;
      phase = 0.85;
      halo = 10;
      whiten = 0.35;
    })
    (seed "spark-4" "white" 1817 606 {
      r = 35;
      period = 2600;
      phase = 0.3;
      halo = 5;
      grow = 0.2;
    })
    (seed "spark-5" "white" 136 853 {
      r = 35;
      period = 3100;
      phase = 0.55;
      halo = 5;
      grow = 0.2;
    })
    (seed "spark-6" "white" 2361 517 {
      r = 30;
      period = 3600;
      phase = 0.75;
      halo = 5;
      grow = 0.2;
    })
    (seed "spark-7" "white" 1799 1257 {
      r = 30;
      period = 2900;
      phase = 0.1;
      halo = 5;
      grow = 0.2;
    })
    (seed "spark-8" "white" 168 1113 {
      r = 25;
      period = 3300;
      phase = 0.45;
      halo = 5;
      grow = 0.2;
    })
    (seed "ray-a" "white" 1345 255 {
      r = 110;
      period = 5000;
      phase = 0.6;
      halo = 16;
      dim = 0.2;
      grow = 0.04;
      frame_ms = 140;
    })
    (seed "ray-b" "white" 920 322 {
      r = 150;
      period = 5400;
      phase = 0.25;
      halo = 16;
      dim = 0.2;
      grow = 0.04;
      frame_ms = 140;
    })
  ];

  seeds = coreSeeds ++ lib.optionals withExtras extraSeeds;

  overlays =
    pkgs.runCommand "sparkle-overlays"
      {
        nativeBuildInputs = [ python ];
      }
      ''
        python ${./sparkles.py} ${wallpaper} $out ${pkgs.writeText "sparkle-seeds.json" (builtins.toJSON seeds)} \
          --width 2560 --height 1440
      '';

  # Centre and size of each GIF, computed by the script (read at eval time, the
  # same pattern as the matugen scheme in lib/matugen.nix).
  manifest = builtins.fromJSON (builtins.readFile "${overlays}/manifest.json");

  names = map (s: s.name) seeds;
  id = name: "sparkle_${name}";
in
{
  # Listed first so the sparkles are drawn beneath the clock/weather/media widgets.
  order = map id names;

  widgets = lib.listToAttrs (
    map (
      name:
      lib.nameValuePair (id name) {
        type = "sticker";
        inherit output;
        cx = manifest.${name}.cx + 0.0;
        cy = manifest.${name}.cy + 0.0;
        # A sticker fits its image into a 200px box unless told otherwise, so the
        # box must be the GIF's own pixel size or it renders at the wrong scale.
        box_width = manifest.${name}.w + 0.0;
        box_height = manifest.${name}.h + 0.0;
        settings = {
          image_path = "${overlays}/${name}.gif";
          # Stickers get a card behind them by default; a sparkle must not.
          background = false;
        };
      }
    ) names
  );
}
