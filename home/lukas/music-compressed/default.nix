{ pkgs, ... }:

let
  bitrate = 256;
  python = pkgs.python3.withPackages (ps: [ ps.mutagen ]);

  musicCompress = pkgs.writeShellApplication {
    name = "music-compress";
    runtimeInputs = [ pkgs.coreutils pkgs.util-linux pkgs.opus-tools ];
    text = ''
      if [[ $# == 1 && ( $1 == --help || $1 == -h ) ]]; then
        echo "Usage: music-compress"
        echo "Update ~/music-compressed from ~/music using ${toString bitrate} kbps Opus."
        exit 0
      elif (( $# )); then
        echo "Usage: music-compress" >&2
        exit 2
      fi

      exec 9< "$HOME/music"
      if ! flock --nonblock 9; then
        echo "music-compress is already running." >&2
        exit 1
      fi

      exec nice -n 15 ionice -c 3 ${python}/bin/python3 ${./mirror.py} ${toString bitrate}
    '';
  };
in
{
  home.packages = [ musicCompress ];
}
