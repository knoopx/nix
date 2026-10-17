{ pkgs
, lib
, ...
}:
{
  home.packages = with pkgs;[
    projects
  ];

  xdg.configFile."projects/config.json".text = lib.toJSON {
    roots = [ "~/Projects" ];
    commands = [
      {
        id = "open";
        keys = [ [ "ctrl" "o" ] ];
        cmd = "xdg-open";
        args = [ "{path}" ];
        quit = true;
      }
      {
        id = "changes";
        keys = [ [ "ctrl" "j" ] ];
        cmd = "changes";
        args = [ "{path}" ];
        quit = true;
      }
      {
        id = "terminal";
        keys = [ [ "ctrl" "k" ] ];
        cmd = "kitty";
        args = [ "{path}" ];
        quit = true;
      }
      {
        id = "pi";
        keys = [ [ "ctrl" "p" ] ];
        cmd = "kitty";
        args = [ "-d" "{path}" "pi" ];
        quit = true;
      }
      {
        id = "quit";
        keys = [ "escape" ];
        quit = true;
      }
    ];
  };
}
