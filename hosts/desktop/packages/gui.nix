{ inputs
, pkgs
, ...
}: {
  environment.systemPackages = with pkgs; [
    nfoview # .NFO file viewer (custom, GTK-based)
    nicotine-plus # SoulSeek P2P file-sharing client (GNOME)
    prusa-slicer # 3D printer G-code generator
    transmission_4-gtk # BitTorrent client (GTK/GNOME)
    bobby
    photocraft
    figcraft
    deckcraft
    wordcraft
    gridcraft
    solidcraft
    zapfast
    inputs.calc.packages.x86_64-linux.default
  ];
}
