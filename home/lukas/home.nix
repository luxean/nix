{ config, nixpkgs-unstable, pkgs, ... }:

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
  imports = [
    ./niri
    ./zed
  ];

  home.username = "lukas";
  home.homeDirectory = "/home/lukas";

  xdg.userDirs = {
    enable = true;
    download = "${config.home.homeDirectory}/downloads";
  };

  systemd.user.tmpfiles.rules = [
    "L %h/.trash - - - - ${config.xdg.dataHome}/Trash"
  ];

  fonts.fontconfig.enable = true;

  gtk = {
    enable = true;
    colorScheme = "dark";
  };

  programs.git.enable = true;
  programs.zsh = {
    enable = true;
    shellAliases.z = "zeditor";
  };

  programs.starship = {
    enable = true;
    enableZshIntegration = true;
    settings = {
      "$schema" = "https://starship.rs/config-schema.json";
      add_newline = true;
      format = "$directory$git_branch\n$character";
      right_format = "$git_status";
      palette = "catppuccin_mocha";

      directory = {
        style = "bold lavender";
        truncation_length = 5;
        truncate_to_repo = false;
        truncation_symbol = ".../";
      };

      git_branch.style = "bold mauve";

      palettes.catppuccin_mocha = {
        lavender = "#b4befe";
        mauve = "#cba6f7";
        green = "#a6e3a1";
        red = "#f38ba8";
      };
    };
  };

  programs.fuzzel = {
    enable = true;
    settings.colors = {
      background = "1e1e2edd";
      text = "cdd6f4ff";
      prompt = "bac2deff";
      placeholder = "7f849cff";
      input = "cdd6f4ff";
      match = "b4befeff";
      selection = "585b70ff";
      selection-text = "cdd6f4ff";
      selection-match = "b4befeff";
      counter = "7f849cff";
      border = "b4befeff";
    };
  };

  programs.foot = {
    enable = true;
    settings.main = {
      font = "JetBrainsMonoNL Nerd Font Mono:size=12";
      include = "${footMocha}";
      initial-color-theme = "dark";
    };
  };

  programs.firefox = {
    enable = true;
    policies.DefaultDownloadDirectory = "\${home}/downloads";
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
    gh
    mpv
    nerd-fonts.jetbrains-mono
    nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system}.codex
    playerctl
    ripgrep
    spotify
    fd
    transmission_4-gtk
    vesktop
  ];

  # Home Manager's compatibility baseline; do not bump on routine upgrades.
  home.stateVersion = "26.05";
}
