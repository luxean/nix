{ osConfig, pkgs, ... }:

let
  niriDefaults = pkgs.runCommand "niri-default-config.kdl" { } ''
    sed '/spawn "swaylock"/d' \
      "${osConfig.programs.niri.package.doc}/share/doc/niri/default-config.kdl" > "$out"
  '';
in
{
  home.username = "lukas";
  home.homeDirectory = "/home/lukas";

  programs.git.enable = true;
  programs.zsh.enable = true;
  programs.foot.enable = true;
  programs.fuzzel.enable = true;

  xdg.configFile."niri/config.kdl".text = ''
    include "${niriDefaults}"

    binds {
      Mod+T hotkey-overlay-title="Open Terminal (Foot)" { spawn "foot"; }
    }
  '';

  home.packages = with pkgs; [
    brightnessctl
    codex
    firefox
    playerctl
    ripgrep
    fd
  ];

  # Home Manager's compatibility baseline; do not bump on routine upgrades.
  home.stateVersion = "26.05";
}
