{ nixosConfig, ... }:
let
  palette = nixosConfig.defaults.colorScheme.palette;

  toHex2 = n:
    let
      digits = [ "0" "1" "2" "3" "4" "5" "6" "7" "8" "9" "a" "b" "c" "d" "e" "f" ];
      hi = builtins.div n 16;
    in
      "${builtins.elemAt digits hi}${builtins.elemAt digits (n - hi * 16)}";

  # Parse a hex string (no 0x prefix) into an integer — inverse of toHex2.
  hexToInt = s:
    let
      digit = {
        "0" = 0; "1" = 1; "2" = 2; "3" = 3; "4" = 4; "5" = 5;
        "6" = 6; "7" = 7; "8" = 8; "9" = 9;
        "a" = 10; "A" = 10; "b" = 11; "B" = 11;
        "c" = 12; "C" = 12; "d" = 13; "D" = 13;
        "e" = 14; "E" = 14; "f" = 15; "F" = 15;
      };
      step = acc: rest:
        if rest == "" then acc
        else step
          (acc * 16 + builtins.getAttr (builtins.substring 0 1 rest) digit)
          (builtins.substring 1 (builtins.stringLength rest - 1) rest);
    in
      step 0 s;

  # Mix `pct` percent of hex colour `b` into hex colour `a`, yielding RRGGBB.
  mix = a: b: pct:
    let
      rgb = hex: {
        r = hexToInt (builtins.substring 0 2 hex);
        g = hexToInt (builtins.substring 2 2 hex);
        b = hexToInt (builtins.substring 4 2 hex);
      };
      ca = rgb a;
      cb = rgb b;
      lerp = x: y: toHex2 (builtins.floor (x + (y - x) * pct / 100 + 0.5));
    in
      (lerp ca.r cb.r) + (lerp ca.g cb.g) + (lerp ca.b cb.b);

  background = palette.base00;
  foreground = palette.base05;
  accent = palette.base0D;

  # ZapFast theme (https://zapfast.rocks/themes/) generated from the base16
  # palette, following the upstream contrib/omarchy/zapfast.json.tpl colour
  # mapping.
  theme = builtins.toJSON {
    base = "dark";
    colors = {
      window = "#${background}";
      panel = "#${mix background foreground 5}";
      surface = "#${mix background foreground 12}";
      surface_hover = "#${mix background foreground 17}";
      surface_active = "#${mix background foreground 24}";
      outline = "#${mix background foreground 26}";
      text = "#${foreground}";
      secondary = "#${mix background foreground 70}";
      dim = "#${mix background foreground 50}";
      accent = "#${accent}";
      accent_hover = "#${mix accent foreground 15}";
      on_accent = "#${background}";
      danger = "#${palette.base08}";
      warning = "#${palette.base0A}";
      chat = "#${background}";
      bubble_in = "#${mix background foreground 14}";
      bubble_out = "#${mix background accent 32}";
      link = "#${accent}";
      read = "#${palette.base0D}";
    };
  };
in {
  xdg.configFile."zapfast/themes/custom.json".text = theme + "\n";
}
