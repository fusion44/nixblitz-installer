{pkgs, ...}: {
  packages = [
    pkgs.alejandra
    pkgs.statix
    pkgs.nixd
  ];

  languages = {
    nix.enable = true;
  };
}
