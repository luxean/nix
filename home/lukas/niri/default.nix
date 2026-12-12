{ clipvault, config, osConfig, pkgs, ... }:

let
  niriDefaults = pkgs.runCommand "niri-defaults-without-binds.kdl" { } ''
    sed '/^binds {$/,/^}$/d' \
      "${osConfig.programs.niri.package.doc}/share/doc/niri/default-config.kdl" > "$out"
  '';

  clipvaultPackage = pkgs.rustPlatform.buildRustPackage {
    pname = "clipvault";
    version = (pkgs.lib.importTOML "${clipvault}/Cargo.toml").package.version;
    src = clipvault;
    cargoLock.lockFile = "${clipvault}/Cargo.lock";
    nativeBuildInputs = [ pkgs.pkg-config ];
    buildInputs = [ pkgs.sqlite ];

    preCheck = ''
      export HOME="$TMPDIR/home"
      mkdir -p "$HOME"
    '';
  };

  quicksearch = pkgs.writeShellApplication {
    name = "niri-quicksearch";
    runtimeInputs = [
      config.programs.fuzzel.package
      config.programs.zed-editor.package
      pkgs.fd
      pkgs.xdg-utils
    ];
    text = ''
      cd "$HOME"
      target=$(fd --hidden --ignore-file ${./quicksearch-fdignore} . | fuzzel --dmenu --width 120) || exit 0
      if [[ -z "$target" ]]; then
        exit 0
      fi

      if [[ -d "$target" && ( "$target" == projects/?* || "$target" == .config/ ) ]]; then
        exec zeditor "$target"
      fi
      exec xdg-open "$target"
    '';
  };
in
{
  xdg.configFile."niri/config.kdl".text = ''
    include "${niriDefaults}"
    ${builtins.readFile ./config.kdl}
    include "${./hosts/${osConfig.networking.hostName}.kdl}"
  '';

  xdg.configFile."niri/selenite-keymap.xkb" = pkgs.lib.mkIf (osConfig.networking.hostName == "selenite") {
    text = ''
      xkb_keymap {
          xkb_keycodes { include "evdev+aliases(qwerty)" };
          xkb_types { include "complete" };
          xkb_compat { include "complete" };
          xkb_symbols {
              include "pc+us+sk(qwerty):2+inet(evdev)+capslock(super)"
              replace key <DELE> { type = "ONE_LEVEL", [ Home ] };
              replace key <LSGT> { type = "ONE_LEVEL", [ Shift_L ] };
              modifier_map Shift { <LSGT> };
          };
      };
    '';
  };

  home.packages = [
    clipvaultPackage
    pkgs.wl-clipboard
    quicksearch
  ];
}
