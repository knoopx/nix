{ ... }:
{
  # desktop is the only GPU host, so it is the one that installs and runs the engine.
  # The models it serves are declared in modules/nixos/defaults/models.nix and evaluated
  # on every host, because pi writes them to models.json everywhere and points at this
  # machine (desktop:5090) from the others.
  basalt.enable = true;
}