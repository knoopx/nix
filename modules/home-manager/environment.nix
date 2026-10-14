{ nixosConfig
, lib
, pkgs
, ...
}: {
  xdg.enable = true;
  home.sessionVariables = {
    EDITOR = lib.getExe nixosConfig.defaults.apps.editor.package;
    DEFAULT_BROWSER = lib.getExe nixosConfig.defaults.apps.browser.package;
    _JAVA_AWT_WM_NONREPARENTING = "1";

    TRITON_LIBCUDA_PATH = "/run/opengl-driver/lib/";


    LD_LIBRARY_PATH =
      "/run/opengl-driver/lib/:/run/current-system/sw/share/nix-ld/lib"
      + ":"
      + lib.makeLibraryPath [
        pkgs.libxkbcommon
        pkgs.wayland
        pkgs.libx11
        pkgs.libxcb
        pkgs.libglvnd
        pkgs.vulkan-loader
      ];
  };
}
