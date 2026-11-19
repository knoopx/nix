{ lib, ... }:
with lib; {
  options.defaults = {
    display = mkOption {
      type = types.submodule {
        options = {
          width = mkOption {
            type = types.int;
            description = "Display width in pixels";
          };
          height = mkOption {
            type = types.int;
            description = "Display height in pixels";
          };
          idleTimeout = mkOption {
            type = types.int;
            description = "Idle timeout in seconds before powering off monitors";
          };
          idleTimeoutAC = mkOption {
            type = types.nullOr types.int;
            default = null;
            description = "Idle timeout in seconds on AC (null to use idleTimeout)";
          };
          lockEnabled = mkOption {
            type = types.bool;
            default = true;
            description = "Lock the screen on sleep and idle";
          };
          windowSize = mkOption {
            type = types.listOf types.int;
            description = "Default window size [width, height]";
          };
          sidebarWidth = mkOption {
            type = types.int;
            description = "Default sidebar width in pixels";
          };
          defaultColumnWidthPercent = mkOption {
            type = types.float;
            description = "Default column width";
          };
          columnWidthPercentPresets = mkOption {
            type = types.listOf types.float;
            description = "List of column width percentage presets";
          };
          windowRules = mkOption {
            type = types.listOf types.attrs;
            description = "List of window rules for the window manager";
          };
          layerRules = mkOption {
            type = types.listOf types.attrs;
            description = "List of layer rules for the window manager";
          };
        };
      };
      description = "Display configuration settings";
    };
  };

  config = {
    defaults = {
      display = {
        width = 1920 * 2;
        height = 1080 * 2;
        idleTimeout = 5 * 60;
        windowSize = [ 1240 900 ];
        sidebarWidth = 200;
        defaultColumnWidthPercent = 0.5;
        columnWidthPercentPresets = [ 0.5 0.33 ];

        windowRules = [
          {
            draw-border-with-background = false;
            geometry-corner-radius = {
              top-left = 8.0;
              top-right = 8.0;
              bottom-left = 8.0;
              bottom-right = 8.0;
            };
            clip-to-geometry = true;
          }
          {
            matches = [{ is-floating = true; }];
            geometry-corner-radius = {
              top-left = 16.0;
              top-right = 16.0;
              bottom-left = 16.0;
              bottom-right = 16.0;
            };
          }
          {
            matches = [{ app-id = "projects"; }];
            open-floating = true;
            default-column-width.fixed = 800;
            default-window-height.fixed = 600;
          }
          {
            matches = [{ app-id = "scrcpy"; }];
            open-floating = false;
            default-column-width.fixed = 472;
            geometry-corner-radius = {
              top-left = 18.0;
              top-right = 18.0;
              bottom-left = 18.0;
              bottom-right = 18.0;
            };
          }
          {
            matches = [{ app-id = "org.gnome.NautilusPreviewer"; }];
            open-floating = true;
            default-window-height.proportion = 0.75;
          }
          {
            matches = [
              { app-id = "io.bassi.Amberol"; }
              { app-id = "plexamp"; }
            ];
            default-column-width.proportion = 0.25;
          }
          {
            matches = [
              { app-id = "kitty"; }
            ];
            default-column-width.proportion = 0.33;
          }
          {
            matches = [
              { app-id = "net.knoopx.mu"; }
            ];
            default-column-width.proportion = 0.33;
          }
          {
            # The "Back on desktop" card: linux/hud.js makes it a 460x230
            # transparent, frameless, click-through Electron window with a small
            # pill in the middle, so niri's border, shadow and 16px floating
            # corners only outline the empty space around what is actually
            # visible. Fixed size is the only handle: Electron reports app-id
            # "twindesk" and title "TwinDesk" for the main window too, but that
            # one is resizable and so tiles. Same treatment for TwinDesk's other
            # fixed-size overlays, which draw their own edges (or none).
            # open-focused: the HUD asks not to be focusable (focusable: false),
            # so it should not take the keyboard when it appears.
            matches = [{ app-id = "twindesk"; is-floating = true; }];
            border.enable = false;
            shadow.enable = false;
            geometry-corner-radius = {
              top-left = 0.0;
              top-right = 0.0;
              bottom-left = 0.0;
              bottom-right = 0.0;
            };
            clip-to-geometry = false;
            opacity = 1.0;
            open-focused = false;
          }
          {
            matches = [
              { title = "/dev/video0"; }
            ];
            default-column-width.fixed = 400;
            default-window-height.fixed = 300;
            open-floating = true;
            open-focused = false;
            default-floating-position = {
              x = 12;
              y = 12;
              relative-to = "bottom-right";
            };
          }
          {
            matches = [
              { app-id = "mpv"; }
            ];
            open-fullscreen = true;
          }
          {
            matches = [
              { app-id = "scrcpy"; }
              { title = "[Ll]ogin"; }
              { title = "Photos"; }
              { title = "[Ss]ign-?in"; }
              { title = "[Pp]assword"; }
              { title = "Calendar"; }
              { title = "Meet"; }
              { title = "Notion"; }
              { title = "Slack"; }
              { title = "Reddit"; }
              { title = "Telegram"; }
              { title = "Discord"; }
              { title = "WhatsApp"; }
              { title = "Vicinae Launcher"; }
              { title = "Gmail"; }
              { app-id = "org.gnome.Nautilus"; }
            ];
            block-out-from = "screen-capture";
          }
          {
            matches = [{ is-active = false; }];
            opacity = 0.9;
          }
          {
            matches = [{ is-floating = true; }];
            opacity = 1.0;
          }
        ];

        layerRules = [
          {
            matches = [{ namespace = "notifications"; }];
            block-out-from = "screen-capture";
          }
          {
            matches = [{ namespace = "^wallpaper$"; }];
            place-within-backdrop = true;
          }
        ];
      };
    };
  };
}
