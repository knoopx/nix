{pkgs}: let
  pname = "zapfast";
  version = "0.21.3";

  src = pkgs.fetchFromGitHub {
    owner = "crmne";
    repo = "zapfast";
    rev = "v${version}";
    hash = "sha256-eDXn2wSXK7zYx+6ZUBP2r2ovjsGzHxR3G7REq+ermQY=";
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
      # zapfast 0.21.2 bindgen-wraps a C header (wrapper.h): the hook sets
      # LIBCLANG_PATH and BINDGEN_EXTRA_CLANG_ARGS for libclang.so.
      pkgs.rustPlatform.bindgenHook
    ];

    buildInputs = with pkgs; [
      alsa-lib
      libGL
      libx11
      # zapfast 0.21.2 pulls libspa-sys, whose build.rs pkg-configs for
      # libpipewire-0.3.
      pipewire
      # zapfast 0.21.2 depends on openssl-sys (via whatsapp-rust/reqwest and via
      # the bundled SQLCipher's crypto backend), and nixpkgs sets
      # OPENSSL_NO_VENDOR=1, so the system OpenSSL must be found through
      # pkg-config.
      openssl
    ];

    # zapfast asks rusqlite for `bundled-sqlcipher-vendored-openssl`, so
    # libsqlite3-sys must compile the SQLCipher amalgamation it ships (the
    # message archive is a SQLCipher database). nixpkgs' cargoSetupHook exports
    # LIBSQLITE3_SYS_USE_PKG_CONFIG=1 in preConfigure, which instead sends the
    # crate down its system-library path: with the sqlcipher features on it
    # probes pkg-config for `sqlcipher`, and when that misses it emits a bare
    # `-lsqlcipher` with no search path -> `ld: cannot find -lsqlcipher`.
    # The hook exports the value, so undo it after preConfigure. OpenSSL still
    # comes from nixpkgs (OPENSSL_NO_VENDOR stays set for openssl-sys), which
    # also keeps the vendored OpenSSL, and with it the C compiler, out of the
    # runtime closure.
    postConfigure = ''
      export LIBSQLITE3_SYS_USE_PKG_CONFIG=0
    '';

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
