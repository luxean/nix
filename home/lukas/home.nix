{ config, lib, nixpkgs-unstable, pkgs, ... }:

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

  spotifyWayland = pkgs.symlinkJoin {
    name = "spotify-wayland-${pkgs.spotify.version}";
    paths = [ pkgs.spotify ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    # Spotify can pick XWayland even in a Wayland session when DISPLAY is set.
    # https://github.com/NixOS/nixpkgs/issues/531950
    postBuild = ''
      wrapProgram "$out/bin/spotify" --add-flags --ozone-platform=wayland
    '';
    inherit (pkgs.spotify) meta;
  };
in
{
  imports = [
    ./bump.nix
    ./music.nix
    ./niri
    ./zed
  ];

  home.username = "lukas";
  home.homeDirectory = "/home/lukas";

  xdg.userDirs = {
    enable = true;
    desktop = config.home.homeDirectory;
    documents = config.home.homeDirectory;
    download = "${config.home.homeDirectory}/downloads";
    music = "${config.home.homeDirectory}/music";
  };

  home.activation.setupTrash = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${pkgs.writeShellScript "setup-home-trash" ''
      set -eu
      home_trash="$1/.trash"
      xdg_trash="$2/Trash"

      exec 9< "$1"
      ${pkgs.util-linux}/bin/flock 9

      if [[ -L "$xdg_trash" && $(readlink -- "$xdg_trash") == "$home_trash" && ! -L "$home_trash" ]]; then
        mkdir -p -m 700 -- "$home_trash"
        exit 0
      fi

      home_link=$(readlink -- "$home_trash" || true)
      if [[ -L "$xdg_trash" || ( -e "$xdg_trash" && ! -d "$xdg_trash" ) ||
            ( -e "$home_trash" || -L "$home_trash" ) && "$home_link" != "$xdg_trash" && "$home_link" != "$home_trash" ]]; then
        echo "Cannot relocate trash because $home_trash or $xdg_trash is already in use." >&2
        exit 1
      fi

      if [[ -d "$xdg_trash" ]]; then
        # Stage the new link so the exchange keeps the XDG path available throughout the move.
        ln -sfnT -- "$home_trash" "$home_trash"
        if ! mv --exchange --no-copy -T -- "$home_trash" "$xdg_trash"; then
          ln -sfnT -- "$xdg_trash" "$home_trash"
          exit 1
        fi
      else
        if [[ -L "$home_trash" ]]; then
          unlink -- "$home_trash"
        fi
        mkdir -p -- "$2"
        ln -sT -- "$home_trash" "$xdg_trash"
        mkdir -p -m 700 -- "$home_trash"
      fi
    ''} ${lib.escapeShellArgs [ config.home.homeDirectory config.xdg.dataHome ]}
  '';

  fonts.fontconfig.enable = true;

  gtk = {
    enable = true;
    colorScheme = "dark";
  };

  programs.git.enable = true;
  programs.zsh = {
    enable = true;
    history = {
      size = 100000;
      save = 100000;
    };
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
    settings = {
      opener.mpv = [
        { run = "${lib.getExe pkgs.mpv} -- %s"; desc = "mpv"; orphan = true; }
      ];
      open.prepend_rules = [
        { mime = "video/*"; use = [ "mpv" "play" "reveal" ]; }
      ];
    };
    flavors.catppuccin-mocha = "${yaziFlavors}/catppuccin-mocha.yazi";
    theme.flavor = {
      dark = "catppuccin-mocha";
      light = "catppuccin-mocha";
    };
  };

  services.syncthing = {
    enable = true;
    overrideDevices = false;
    overrideFolders = false;
  };

  home.packages = with pkgs; [
    brightnessctl
    gh
    mpv
    nerd-fonts.jetbrains-mono
    nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system}.codex
    playerctl
    ripgrep
    spotifyWayland
    fd
    transmission_4-gtk
    vesktop
  ];

  # Home Manager's compatibility baseline; do not bump on routine upgrades.
  home.stateVersion = "26.05";
}
