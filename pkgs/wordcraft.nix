{ pkgs }:
let
  pname = "wordcraft";
  version = "0.11.0";
  # NVIDIA Vulkan ICD (share/vulkan/icd.d/nvidia_icd.json + lib/libGLX_nvidia.so.0).
  # In current nixpkgs the driver lives under linuxPackages, and its src is
  # gated on acceptLicense (the repo config only sets allowUnfree).
  nvidiaX11 = pkgs.linuxPackages.nvidia_x11_latest.override { acceptLicense = true; };

  # Runtime dlopen libraries: winit opens windows through the Wayland/X11
  # client libs, wgpu renders through the EGL/Vulkan loaders, and rfd's file
  # dialogs reach xdg-desktop-portal via libdbus-1 — none of which a plain
  # invocation under Nix finds, so the wrapper must export them.
  runtimeLibs = [
    pkgs.wayland
    pkgs.libxkbcommon
    pkgs.libglvnd
    pkgs.vulkan-loader
    nvidiaX11
    pkgs.dbus
    pkgs.libx11
    pkgs.libxcursor
    pkgs.libxi
    pkgs.libxrandr
    pkgs.libxrender
    pkgs.libxext
    pkgs.libxcb
  ];
in
pkgs.rustPlatform.buildRustPackage (finalAttrs: {
  inherit pname version;

  src = pkgs.fetchFromGitHub {
    owner = "storytold";
    repo = "wordcraft";
    tag = "v${finalAttrs.version}";
    hash = "sha256-KykZpvpFAbUkYLjEigX8813tx+IMCHIf7MisSpC8qjQ=";
  };

  cargoHash = "sha256-UGAz/7P//xjWivV+Zhh8ahi5XJEPITdBOATmtW+cYQs=";

  # Build only the native apps; skip xtask.
  cargoBuildFlags = [
    "-p"
    "wordcraft"
    "-p"
    "wordcraft-cli"
  ];

  doCheck = false;

  nativeBuildInputs = [ pkgs.makeWrapper ];

  postInstall = ''
    install -Dm644 packaging/linux/ai.storyteller.wordcraft.desktop \
      $out/share/applications/ai.storyteller.wordcraft.desktop
    # The upstream entry launches by bare name; point it at the wrapped binary.
    # TryExec must go first: "Exec=wordcraft" is a substring of
    # "TryExec=wordcraft", so replacing Exec first would rewrite the TryExec
    # line into a bogus "TryExec=Exec=..." path that fails the entry's
    # launchability check and hides the app from the menu.
    substituteInPlace $out/share/applications/ai.storyteller.wordcraft.desktop \
      --replace-fail "TryExec=wordcraft" "TryExec=$out/bin/wordcraft" \
      --replace-fail "Exec=wordcraft" "Exec=$out/bin/wordcraft"
    for size in 16 24 32 48 64 128 256 512; do
      install -Dm644 \
        assets/app-icon/hicolor/$size\x$size/apps/ai.storyteller.wordcraft.png \
        $out/share/icons/hicolor/$size\x$size/apps/ai.storyteller.wordcraft.png
    done
    wrapProgram $out/bin/wordcraft \
      --set VK_ICD_FILENAMES "${nvidiaX11}/share/vulkan/icd.d/nvidia_icd.json" \
      --suffix LD_LIBRARY_PATH : "${pkgs.lib.makeLibraryPath runtimeLibs}"
  '';

  meta = {
    description = "Open-source, clean-room reimplementation of Microsoft Word in pure Rust (part of ArtCraft)";
    homepage = "https://github.com/storytold/wordcraft";
    changelog = "https://github.com/storytold/wordcraft/releases/tag/v${finalAttrs.version}";
    license = with pkgs.lib.licenses; [
      mit
      asl20
    ];
    mainProgram = "wordcraft";
    maintainers = [ ];
    platforms = pkgs.lib.platforms.unix;
  };
})
