{ lib
, pkgs
, config
, nixosConfig
, ...
}:
let
  palette = nixosConfig.defaults.colorScheme.palette;

  themeId = "k-nix";

  theme = {
    name = "K-Nix";
    author = config.home.username;
    version = 1;
    theme = {
      background = "#${palette.base00}";
      foreground = "#${palette.base05}";
      border = "#${palette.base03}66";
      muted = "#${palette.base02}";
      overlay = "#${palette.base00}8c";
      overlay_foreground = "#${palette.base05}";
      muted_foreground = "#${palette.base04}";
      secondary = "#${palette.base01}";
      secondary_hover = "#${palette.base03}66";
      secondary_active = "#${palette.base04}66";
      primary = "#${palette.base0D}";
      primary_foreground = "#${palette.base00}";
      primary_hover = "#${palette.base0E}b3";
      danger = "#${palette.base08}";
      danger_foreground = "#${palette.base00}";
      danger_hover = "#${palette.base08}b3";
      popover = "#${palette.base01}";
      popover_foreground = "#${palette.base05}";
      progress_bar = "#${palette.base0D}";
      selection = "#${palette.base0D}";
      sidebar = "#${palette.base00}";
      sidebar_accent = "#${palette.base03}66";
      sidebar_border = "#${palette.base02}";
      title_bar_border = "#${palette.base02}";
      table_head = "#${palette.base00}e6";
      table_head_foreground = "#${palette.base04}";
      table_row_border = "#${palette.base02}b3";
      table_hover = "#${palette.base03}66";
      table_active = "#${palette.base0D}33";
      table_active_border = "#${palette.base0D}";
    };
  };

  regularThemeFile = pkgs.writeText "${themeId}.json" (builtins.toJSON theme);

  themesDirectory = "${config.xdg.configHome}/sonora/themes";
  settingsPath = "${config.xdg.configHome}/sonora/settings.json";
in
{
  home.activation.sonoraTheme = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    mkdir -p "${themesDirectory}"
    install -m644 ${regularThemeFile} "${themesDirectory}/${themeId}.json"

    if command -v jq >/dev/null 2>&1; then
      if [ ! -f "${settingsPath}" ]; then
        printf '%s\n' '{"version": 1}' > "${settingsPath}"
      fi
      jq '.appearance.theme = "${themeId}"' "${settingsPath}" > "${settingsPath}.tmp" \
        && mv "${settingsPath}.tmp" "${settingsPath}"
    fi
  '';
}
