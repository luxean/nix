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
    runtimeInputs = [ config.programs.fuzzel.package ] ++ (with pkgs; [
      fd
      xdg-utils
      zed-editor
    ]);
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

  home.packages = [
    clipvaultPackage
    pkgs.wl-clipboard
    pkgs.yazi
    quicksearch
  ];
}
