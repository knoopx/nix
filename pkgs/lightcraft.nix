{ pkgs }:
let
  pname = "lightcraft";
  version = "0.14.0";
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
    repo = "lightcraft";
    tag = "v${finalAttrs.version}";
    hash = "sha256-v6UZTeyxzDZ1bFoYGwvwv6tF11qQNXf4ib8siGjpcHU=";
  };

  cargoHash = "sha256-dM3yj2Jux7zlk9ycTxY3++D/rKIkEqsyAkM304Ute3k=";

  # Build only the native apps; skip lightcraft-web (wasm32) and xtask.
  cargoBuildFlags = [
    "-p"
    "lightcraft"
    "-p"
    "lightcraft-cli"
  ];

  doCheck = false;

  nativeBuildInputs = [ pkgs.makeWrapper ];

  postInstall = ''
    install -Dm644 packaging/linux/ai.storyteller.lightcraft.desktop \
      $out/share/applications/ai.storyteller.lightcraft.desktop
    # The upstream entry launches by bare name; point it at the wrapped binary.
    substituteInPlace $out/share/applications/ai.storyteller.lightcraft.desktop \
      --replace-fail "Exec=lightcraft" "Exec=$out/bin/lightcraft"
    for size in 16 24 32 48 64 128 256 512; do
      install -Dm644 \
        assets/app-icon/hicolor/$size\x$size/apps/ai.storyteller.lightcraft.png \
        $out/share/icons/hicolor/$size\x$size/apps/ai.storyteller.lightcraft.png
    done
    wrapProgram $out/bin/lightcraft \
      --set VK_ICD_FILENAMES "${nvidiaX11}/share/vulkan/icd.d/nvidia_icd.json" \
      --suffix LD_LIBRARY_PATH : "${pkgs.lib.makeLibraryPath runtimeLibs}"
  '';

  meta = {
    description = "Open-source, clean-room reimplementation of Adobe Lightroom in pure Rust";
    homepage = "https://github.com/storytold/lightcraft";
    changelog = "https://github.com/storytold/lightcraft/releases/tag/v${finalAttrs.version}";
    license = with pkgs.lib.licenses; [
      mit
      asl20
    ];
    mainProgram = "lightcraft";
    maintainers = [ ];
    platforms = pkgs.lib.platforms.unix;
  };
})
