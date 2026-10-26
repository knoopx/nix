# mu — the GPU-rendered desktop client for the pi coding agent (github:knoopx/mu).
#
# The upstream flake builds the whole package: the bun --compile binary wrapped
# with the library path the @gpuix/native .node dlopens (libxkbcommon, wayland,
# EGL, Vulkan), the net.knoopx.mu icon, and the .desktop entry whose
# StartupWMClass is `mu`. So the desktop needs only the package: Vicinae finds
# the entry under ~/.nix-profile/share/applications, and the app writes its own
# theme to ~/.config/mu/theme.json.
#
# What it shells out to at runtime already exists in the system: `jj`
# (programs.jujutsu, the changes panel), `trash` (trash-cli, deleting a
# session), `obscura` (the web-search tool) and `xdg-open` (links).
{ pkgs, ... }:
{
  home.packages = [
    pkgs.mu
  ];
}
