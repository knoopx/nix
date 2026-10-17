{ lib
, ...
}:
{
  xdg.configFile."media-viewer/config.json".text = lib.toJSON {
    theme = "dark";
    thumbnailSize = 380;
    gap = 5;
    windowWidth = 1440;
    windowHeight = 900;
    recursive = true;
    commands = [
      {
        id = "rotate";
        keys = [ "r" ];
        cmd = "magick";
        args = [ "-rotate" "90" "{path}" ];
      }
      {
        id = "rotate-reverse";
        keys = [ "shift" "r" ];
        cmd = "magick";
        args = [ "-rotate" "-90" "{path}" ];
      }
      {
        id = "open";
        keys = [ "o" ];
        cmd = "xdg-open";
        args = [ "{path}" ];
      }
      {
        id = "delete";
        keys = [ "delete" ];
        cmd = "trash";
        args = [ "{path}" ];
      }
    ];
    shortcuts = [ ];
  };
}
