{pkgs}: let
  pname = "photocraft";
  version = "0.16.0";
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
      repo = "photocraft";
      tag = "v${finalAttrs.version}";
      hash = "sha256-uaZmzQb4B1zZ2XrZHjHzI/uEVGdoYRFeh10GHIxzjDA=";
    };

    cargoHash = "sha256-O1tUKAWSvLmOEUbpVub8bczHpoXH6XxXKSPGRVkjsHs=";

    cargoBuildFlags = [
      "-p"
      "photocraft"
      "-p"
      "photocraft-cli"
    ];

    doCheck = false;

    nativeBuildInputs = [ pkgs.makeWrapper ];

    postInstall = ''
      install -Dm644 packaging/linux/ai.storyteller.photocraft.desktop \
        $out/share/applications/ai.storyteller.photocraft.desktop
      # The upstream entry launches by bare name; point it at the wrapped binary.
      # TryExec must go first: "Exec=photocraft" is a substring of
      # "TryExec=photocraft", so replacing Exec first would rewrite the TryExec
      # line and the --replace-fail check below would no longer match.
      substituteInPlace $out/share/applications/ai.storyteller.photocraft.desktop \
        --replace-fail "TryExec=photocraft" "TryExec=$out/bin/photocraft" \
        --replace-fail "Exec=photocraft" "Exec=$out/bin/photocraft"
      for size in 16 24 32 48 64 128 256 512; do
        install -Dm644 \
          assets/app-icon/hicolor/$size\x$size/apps/ai.storyteller.photocraft.png \
          $out/share/icons/hicolor/$size\x$size/apps/ai.storyteller.photocraft.png
      done
      wrapProgram $out/bin/photocraft \
        --set VK_ICD_FILENAMES "${nvidiaX11}/share/vulkan/icd.d/nvidia_icd.json" \
        --suffix LD_LIBRARY_PATH : "${pkgs.lib.makeLibraryPath runtimeLibs}"
    '';

    meta = {
      description = "Open-source, clean-room reimplementation of Adobe Photoshop in pure Rust";
      homepage = "https://github.com/storytold/photocraft";
      changelog = "https://github.com/storytold/photocraft/releases/tag/v${finalAttrs.version}";
      license = with pkgs.lib.licenses; [
        mit
        asl20
      ];
      mainProgram = "photocraft";
      maintainers = [ ];
      platforms = pkgs.lib.platforms.unix;
    };
  })
