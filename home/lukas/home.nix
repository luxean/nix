{ nixpkgs-unstable, pkgs, ... }:

{
  imports = [ ./niri ];

  home.username = "lukas";
  home.homeDirectory = "/home/lukas";

  programs.git.enable = true;
  programs.zsh.enable = true;
  programs.foot.enable = true;
  programs.fuzzel.enable = true;

  home.packages = with pkgs; [
    brightnessctl
    nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system}.codex
    firefox
    playerctl
    ripgrep
    fd
    vesktop
  ];

  # Home Manager's compatibility baseline; do not bump on routine upgrades.
  home.stateVersion = "26.05";
}
