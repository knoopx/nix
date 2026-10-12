{pkgs}: let
  pname = "zapfast";
  version = "0.20.1";

  src = pkgs.fetchFromGitHub {
    owner = "crmne";
    repo = "zapfast";
    rev = "v${version}";
    hash = "sha256-kkj9oikkNAxMlLC4zMJNPUqB/HQ47h+mmhowOBJoD1E=";
  };
in
  pkgs.rustPlatform.buildRustPackage {
    inherit pname version src;

    # Import registry dependencies directly from Cargo.lock; git dependencies
    # (whatsapp-rust, fastframe, egui/winit forks) stay pinned to their locked
    # revisions.
    cargoLock = {
      lockFile = src + "/Cargo.lock";
      allowBuiltinFetchGit = true;
    };

    nativeBuildInputs = with pkgs; [
      pkg-config
      cmake
      perl
      makeWrapper
      # zapfast 0.20.1 bindgen-wraps a C header (wrapper.h): the hook sets
      # LIBCLANG_PATH and BINDGEN_EXTRA_CLANG_ARGS for libclang.so.
      pkgs.rustPlatform.bindgenHook
    ];

    buildInputs = with pkgs; [
      alsa-lib
      libGL
      libx11
      # zapfast 0.20.1 pulls libspa-sys, whose build.rs pkg-configs for
      # libpipewire-0.3.
      pipewire
    ];

    doCheck = false;

    postFixup = ''
      # The GUI dlopens its Wayland, X11 and GL libraries at run time.
      wrapProgram $out/bin/zapfast \
        --prefix LD_LIBRARY_PATH : ${
          pkgs.lib.makeLibraryPath (with pkgs; [
            libxkbcommon
            wayland
            libGL
            libx11
            libxcursor
            libxi
            libxrandr
          ])
        }
    '';

    postInstall = ''
      install -Dm644 packaging/applications/zapfast.desktop \
        $out/share/applications/zapfast.desktop
      install -Dm644 packaging/icons/zapfast.svg \
        $out/share/icons/hicolor/scalable/apps/zapfast.svg
      install -Dm644 contrib/omarchy/zapfast.json.tpl \
        $out/share/zapfast/omarchy/zapfast.json.tpl
      install -Dm755 contrib/omarchy/zapfast-theme \
        $out/share/zapfast/omarchy/zapfast-theme
    '';

    meta = {
      description = "A native WhatsApp client built with Rust and egui";
      homepage = "https://zapfast.rocks";
      license = with pkgs.lib.licenses; [ mit gpl2Only ];
      maintainers = [ ];
      mainProgram = "zapfast";
      platforms = [ "x86_64-linux" "aarch64-linux" ];
    };
  }
