{ pkgs }:
let
  pname = "shapecraft";
  version = "0.10.5";

  # Open CASCADE is the geometric kernel: crates/kernel-occt compiles a C++
  # shim against its headers and links libTK* dynamically, so OCCT is needed at
  # build time (OCCT_INCLUDE_DIR / OCCT_LIB_DIR for build.rs, which only knows
  # the brew/FHS prefixes) and at run time.
  #
  # nixpkgs' 7.9.3 is built with GCC 16, which miscompiles it: the engine's own
  # tests segfault inside BRepAlgoAPI_Cut / Extrema_ExtCC. Upstream's flake
  # devShell rebuilds the same source with GCC 14 and passes, so do the same
  # here — and build this package with that toolchain too, so the shim and the
  # C++ runtime the app links match the ones OCCT was built with.
  toolchain = pkgs.gcc14Stdenv;
  occt = pkgs.opencascade-occt;
  # occt = pkgs.opencascade-occt.override { stdenv = toolchain; };

  # Loaded with dlopen at run time: winit opens the window through the
  # Wayland/X11 client libs, wgpu renders through the EGL/Vulkan loaders, and
  # rfd's file dialogs reach xdg-desktop-portal via libdbus-1. The GPU drivers
  # themselves (and the NVIDIA EGL/Vulkan ICD descriptions) come from the
  # system's /run/opengl-driver, not from here.
  # 0.8.0 added a dynamic sqlite3 dependency (kernel-occt/update crates link
  # -lsqlite3), so sqlite is needed at build time and on the wrapper's
  # LD_LIBRARY_PATH.
  runtimeLibs = [
    pkgs.sqlite
    pkgs.wayland
    pkgs.libxkbcommon
    pkgs.libglvnd
    pkgs.vulkan-loader
    pkgs.dbus
    pkgs.libx11
    pkgs.libxcursor
    pkgs.libxi
    pkgs.libxrandr
    pkgs.libxrender
    pkgs.libxext
    pkgs.libxcb
  ];

  libraryPath =
    pkgs.lib.makeLibraryPath ([ occt ] ++ runtimeLibs)
    + ":///run/opengl-driver/lib";
in
pkgs.rustPlatform.buildRustPackage (finalAttrs: {
  inherit pname version;

  # Release tags carry the -alpha suffix (0.7.x is still pre-1.0).
  tag = "v${finalAttrs.version}-alpha";

  src = pkgs.fetchFromGitHub {
    owner = "jackharvest";
    repo = "shapecraft";
    tag = finalAttrs.tag;
    hash = "sha256-sm8yFvyxtrTCh7sRHib9SgG81cYzBad088VnfUEJPS8=";
  };

  cargoHash = "sha256-tmZ07Jr8yBOqYD2+NOhaljUX+dYNO+9y9e7KoYUwvlA=";

  # Desktop app and the CLI/MCP server; skip the snap renderer, the Android
  # cdylib, and xtask.
  cargoBuildFlags = [
    "-p"
    "shapecraft"
    "-p"
    "shapecraft-cli"
  ];
  cargoInstallFlags = finalAttrs.cargoBuildFlags;

  # `cargo xtask ci` (the upstream gate) wants the snap renderer and a GPU.
  doCheck = false;

  stdenv = toolchain;

  # Where crates/kernel-occt/build.rs finds Open CASCADE.
  OCCT_INCLUDE_DIR = "${occt}/include/opencascade";
  OCCT_LIB_DIR = "${occt}/lib";

  nativeBuildInputs = [ pkgs.makeWrapper pkgs.pkg-config ];
  buildInputs = [ occt ] ++ runtimeLibs;

  postInstall = ''
    install -Dm644 packaging/linux/shapecraft.desktop \
      $out/share/applications/shapecraft.desktop
    # The upstream entry launches by bare name; point it at the wrapped binary.
    substituteInPlace $out/share/applications/shapecraft.desktop \
      --replace-fail "Exec=shapecraft" "Exec=$out/bin/shapecraft"
    # Icons: the launcher entry uses Icon=shapecraft, resolved through hicolor.
    for size in 16 32 48 64 128 256 512; do
      install -Dm644 assets/icon/png/shapecraft-$size.png \
        $out/share/icons/hicolor/$size\x$size/apps/shapecraft.png
    done
    install -Dm644 assets/icon/shapecraft.svg \
      $out/share/icons/hicolor/scalable/apps/shapecraft.svg
  '';

  # Both binaries dlopen their windowing/rendering libraries (see above); the
  # CLI is wrapped too because it renders headlessly (run/render/bench) and
  # serves MCP, so it needs the same set — and Open CASCADE.
  postFixup = ''
    wrapProgram $out/bin/shapecraft \
      --prefix LD_LIBRARY_PATH : "${libraryPath}" \
      --set-default XDG_DATA_DIRS /usr/local/share:/usr/share \
      --prefix XDG_DATA_DIRS : "$out/share:/run/opengl-driver/share"
    wrapProgram $out/bin/shapecraft-cli \
      --prefix LD_LIBRARY_PATH : "${libraryPath}"
  '';

  meta = {
    description = "Open-source, local-first direct-modeling CAD (STEP/IGES/STL/OBJ and .shapr) on the OpenCASCADE kernel";
    homepage = "https://github.com/jackharvest/shapecraft";
    changelog = "https://github.com/jackharvest/shapecraft/releases/tag/${finalAttrs.tag}";
    license = with pkgs.lib.licenses; [
      mit
      asl20
    ];
    mainProgram = "shapecraft";
    maintainers = [ ];
    platforms = pkgs.lib.platforms.unix;
    sourceProvenance = with pkgs.lib.sourceTypes; [ fromSource ];
  };
})
