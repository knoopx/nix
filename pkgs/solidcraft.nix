{pkgs}: let
  pname = "solidcraft";
  version = "0.23.0";

  # The app dlopen's its windowing/rendering libraries at runtime: winit opens
  # the window through the Wayland/X11 client libs, wgpu renders through the
  # EGL/Vulkan loader, and rfd's file dialogs reach xdg-desktop-portal via
  # libdbus-1 — none of which a plain invocation finds under Nix. The Mesa
  # drivers themselves (and the EGL vendor / Vulkan ICD descriptions) come
  # from the system's /run/opengl-driver (hardware.graphics.enable), not here.
  runtimeLibs = [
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
    pkgs.lib.makeLibraryPath runtimeLibs + ":///run/opengl-driver/lib";
in
  pkgs.rustPlatform.buildRustPackage {
    inherit pname version;

    src = pkgs.fetchFromGitHub {
      owner = "bherbruck";
      repo = "solidcraft";
      tag = "v${version}";
      hash = "sha256-L2d1qBLVk8VdVWjnHvWfBZMDK+NVt0pl4FgY3GBx5U4=";
    };

    cargoHash = "sha256-YvE+eZkvUIFYkKEBcroEFVQCtQyA1DksuiezyuEffRw=";

    # Desktop app + headless CLI (the wasm web runner is excluded). The
    # [patch.crates-io] vendor/ overrides in Cargo.toml resolve inside the
    # fetched source tree.
    cargoBuildFlags = [
      "-p"
      "solidcraft"
      "-p"
      "solidcraft-cli"
    ];
    cargoInstallFlags = [
      "-p"
      "solidcraft"
      "-p"
      "solidcraft-cli"
    ];

    # The test gate (cargo xtask ci) wants a wasm target and a GPU; the
    # sandbox has neither.
    doCheck = false;

    nativeBuildInputs = [ pkgs.makeWrapper ];
    buildInputs = runtimeLibs;

    postInstall = ''
      # The upstream desktop and MIME files live in assets/platforms/linux
      # (the packaging/linux layout is for AppImage/deb/snap only).
      install -Dm644 assets/platforms/linux/ai.storyteller.solidcraft.desktop \
        $out/share/applications/ai.storyteller.solidcraft.desktop
      # The upstream entry launches by bare name; point it at the wrapped binary.
      # TryExec must go first: "Exec=solidcraft" is a substring of
      # "TryExec=solidcraft", so replacing Exec first would rewrite the TryExec
      # line and the --replace-fail check below would no longer match.
      substituteInPlace $out/share/applications/ai.storyteller.solidcraft.desktop \
        --replace-fail "TryExec=solidcraft" "TryExec=$out/bin/solidcraft" \
        --replace-fail "Exec=solidcraft" "Exec=$out/bin/solidcraft"
      install -Dm644 assets/platforms/linux/ai.storyteller.solidcraft.mime.xml \
        $out/share/mime/packages/ai.storyteller.solidcraft.xml

      # The CLI draws the same packaging icons as the other Linux
      # distributions.
      for size in 16 24 32 48 64 128 256 512; do
        icon=$out/share/icons/hicolor/$size\x$size/apps/ai.storyteller.solidcraft.png
        mkdir -p "$(dirname "$icon")"
        $out/bin/solidcraft-cli icon --size "$size" --out "$icon" >/dev/null
      done
    '';

    # The binary needs the runtime libraries on LD_LIBRARY_PATH (see above);
    # XDG_DATA_DIRS adds the packaged icons/desktop file and the driver's
    # EGL/Vulkan share dir.
    postFixup = ''
      wrapProgram $out/bin/solidcraft \
        --prefix LD_LIBRARY_PATH : "${libraryPath}" \
        --set-default XDG_DATA_DIRS /usr/local/share:/usr/share \
        --prefix XDG_DATA_DIRS : "$out/share:/run/opengl-driver/share"
    '';

    meta = {
      description = "Open-source parametric 3D CAD application in pure Rust (desktop, web, and MCP automation)";
      homepage = "https://github.com/bherbruck/solidcraft";
      changelog = "https://github.com/bherbruck/solidcraft/releases";
      license = with pkgs.lib.licenses; [
        mit
        asl20
      ];
      maintainers = [ ];
      mainProgram = "solidcraft";
      platforms = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
    };
  }
