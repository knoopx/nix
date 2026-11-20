{ inputs
, pkgs
, ...
}: {
  environment.systemPackages = with pkgs; [
    nfoview # .NFO file viewer (custom, GTK-based)
    nicotine-plus # SoulSeek P2P file-sharing client (GNOME)
    prusa-slicer # 3D printer G-code generator
    transmission_4-gtk # BitTorrent client (GTK/GNOME)
    photocraft
    figcraft
    solidcraft
    shapecraft
    zapfast
    # twindesk comes from modules/nixos/services/twindesk.nix, on every host.
    inputs.calc.packages.x86_64-linux.default
    inputs.sonora.packages.x86_64-linux.default # Sonora music streaming client (github:sonorahq/sonora)
  ];
}
