{ nixpkgs-unstable, pkgs, ... }:

let
  footMocha = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/catppuccin/foot/99384a83ee9246cd0a38aeee07d8300367724602/themes/catppuccin-mocha.ini";
    hash = "sha256-QVR3EDb3Lkvg2FKbQOli5g1+GpB41WAj6OakHtJorEQ=";
  };

  firefoxMochaLavender = pkgs.fetchurl {
    url = "https://addons.mozilla.org/firefox/downloads/file/3990315/catppuccin_mocha_lavender_git-2.0.xpi";
    hash = "sha256-cCkrC4ZSy6tAjRXSYdxRUPaQ+1u6+W9OcxclbH2beTM=";
  };

  yaziFlavors = pkgs.fetchFromGitHub {
    owner = "yazi-rs";
    repo = "flavors";
    rev = "38c08d8eb9ea0d28c8c911a249a08f27ba2151ac";
    hash = "sha256-lITDt1QvL54u6gbJiGixPyP6lk72f3rkiNPDrUg6G8I=";
  };
in
{
  imports = [ ./niri ];

  home.username = "lukas";
  home.homeDirectory = "/home/lukas";

  programs.git.enable = true;
  programs.zsh.enable = true;
  programs.fuzzel.enable = true;

  programs.foot = {
    enable = true;
    settings.main = {
      include = "${footMocha}";
      initial-color-theme = "dark";
    };
  };

  programs.firefox = {
    enable = true;
    policies.ExtensionSettings."{8446b178-c865-4f5c-8ccc-1d7887811ae3}" = {
      installation_mode = "normal_installed";
      install_url = "file://${firefoxMochaLavender}";
    };
  };

  programs.yazi = {
    enable = true;
    enableZshIntegration = false;
    flavors.catppuccin-mocha = "${yaziFlavors}/catppuccin-mocha.yazi";
    theme.flavor = {
      dark = "catppuccin-mocha";
      light = "catppuccin-mocha";
    };
  };

  home.packages = with pkgs; [
    brightnessctl
    nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system}.codex
    playerctl
    ripgrep
    fd
    vesktop
  ];

  # Home Manager's compatibility baseline; do not bump on routine upgrades.
  home.stateVersion = "26.05";
}
