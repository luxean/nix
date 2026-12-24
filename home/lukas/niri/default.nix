{ clipvault, config, lib, osConfig, pkgs, ... }:

let
  hostName = osConfig.networking.hostName;
  isSelenite = hostName == "selenite";
  niri = lib.getExe osConfig.programs.niri.package;

  niriDefaults = pkgs.runCommand "niri-defaults-without-binds.kdl" { } ''
    sed '/^binds {$/,/^}$/d' \
      "${osConfig.programs.niri.package.doc}/share/doc/niri/default-config.kdl" > "$out"
  '';

  seleniteKeymap = capsAsSuper: ''
    xkb_keymap {
        xkb_keycodes { include "evdev+aliases(qwerty)" };
        xkb_types { include "complete" };
        xkb_compat { include "complete" };
        xkb_symbols {
            include "pc+us+sk(qwerty):2+inet(evdev)${lib.optionalString capsAsSuper "+capslock(super)"}"
            replace key <DELE> { type = "ONE_LEVEL", [ Home ] };
            replace key <LSGT> { type = "ONE_LEVEL", [ Shift_L ] };
            modifier_map Shift { <LSGT> };
        };
    };
  '';

  gamingKeymap = pkgs.writeText "selenite-gaming-keymap.xkb" (seleniteKeymap false);
  gamingConfig = pkgs.writeText "niri-gaming.kdl" ''
    include ${builtins.toJSON "${config.xdg.configHome}/niri/config.kdl"}

    input {
        keyboard {
            xkb {
                options ""
                file "${gamingKeymap}"
            }
        }
    }
  '';
  desktopConfig = "%E/niri/config.kdl";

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
    include "${./hosts/${hostName}.kdl}"
  '';

  xdg.configFile."niri/selenite-keymap.xkb" = lib.mkIf isSelenite {
    text = seleniteKeymap true;
  };

  systemd.user.services.niri-game-caps-lock = lib.mkIf isSelenite {
    Unit = {
      Description = "Use normal Caps Lock in focused games";
      After = [ "niri.service" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = ''${lib.getExe pkgs.python3} ${./game-caps-lock.py} ${niri} "${desktopConfig}" ${gamingConfig} dota2'';
      ExecStopPost = ''-${niri} msg action load-config-file --path "${desktopConfig}"'';
      Restart = "on-failure";
      RestartSec = 2;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  home.packages = [
    clipvaultPackage
    pkgs.wl-clipboard
    quicksearch
  ];
}
