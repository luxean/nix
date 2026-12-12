{ config, lib, pkgs, ... }:

let
  musicDirectory = config.xdg.userDirs.music;
  queueDirectory = "music-queues";
  lastfmConfig = "${config.xdg.configHome}/music/lastfm.conf";

  mpdStart = pkgs.writeShellScript "music-mpd-start" ''
    set -eu
    music_directory=${lib.escapeShellArg musicDirectory}
    ${pkgs.coreutils}/bin/mkdir -p "$music_directory" "$STATE_DIRECTORY/playlists"

    ${pkgs.coreutils}/bin/cat > "$RUNTIME_DIRECTORY/mpd.conf" <<EOF
    music_directory "$music_directory"
    playlist_directory "$STATE_DIRECTORY/playlists"
    db_file "$STATE_DIRECTORY/library"
    state_file "$STATE_DIRECTORY/state"
    sticker_file "$STATE_DIRECTORY/stickers.db"
    bind_to_address "$RUNTIME_DIRECTORY/mpd.sock"
    auto_update "yes"
    restore_paused "yes"
    zeroconf_enabled "no"

    audio_output {
      type "pulse"
      name "Music ($1)"
      mixer_type "software"
    }
    EOF

    exec ${lib.getExe pkgs.mpd} --no-daemon "$RUNTIME_DIRECTORY/mpd.conf"
  '';

  mpdas = pkgs.mpdas.overrideAttrs (old: {
    # Each service has its own persistent working directory for offline scrobbles.
    postPatch = (old.postPatch or "") + ''
      substituteInPlace cache.cpp --replace-fail 'getenv("HOME")' '"."'
    '';
  });

  scrobblerStart = pkgs.writeShellScript "music-scrobbler-start" ''
    set -eu
    exec ${lib.getExe mpdas} -c <(
      printf 'host = %s/music-%s/mpd.sock\n' "$XDG_RUNTIME_DIR" "$1"
      ${pkgs.coreutils}/bin/cat ${lib.escapeShellArg lastfmConfig}
    )
  '';

  music = pkgs.writeShellApplication {
    name = "music";
    runtimeInputs = [ pkgs.systemd pkgs.rmpc ];
    text = ''
      case "''${1-}" in
        -h|--help)
          printf '%s\n' \
            'Usage: music [QUEUE [RMPC_COMMAND ...]]' \
            '       music --list' \
            'Run music with no arguments to open the main queue.' \
            'Use a new queue name to create another queue.' \
            'Music folder: ${musicDirectory}' \
            'Last.fm config: ${lastfmConfig} (username and password in INI format)'
          exit 0
          ;;
        --list)
          for directory in ${lib.escapeShellArg "${config.xdg.stateHome}/${queueDirectory}"}/*/; do
            [[ -d "$directory" ]] || continue
            directory="''${directory%/}"
            printf '%s\n' "''${directory##*/}"
          done
          exit 0
          ;;
      esac

      queue="''${1-main}"
      if [[ ! "$queue" =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]{0,31}$ ]]; then
        printf 'Use a queue name of 1–32 letters, digits, hyphens, or underscores, starting with a letter or digit.\n' >&2
        exit 2
      fi
      if (( $# > 0 )); then
        shift
      fi

      systemctl --user start "music-mpd@$queue.service"
      if [[ -f ${lib.escapeShellArg lastfmConfig} ]]; then
        systemctl --user start --no-block "music-scrobbler@$queue.service"
      fi
      if (( $# == 0 )) && [[ -t 1 ]]; then
        printf '\033]0;Music · %s\007' "$queue"
      fi
      exec rmpc --address "$XDG_RUNTIME_DIR/music-$queue/mpd.sock" "$@"
    '';
  };
in
{
  home.packages = [ music ];

  programs.rmpc = {
    enable = true;
    config = builtins.readFile ./rmpc.ron;
  };

  systemd.user.services = {
    "music-mpd@" = {
      Unit = {
        Description = "Music player queue %i";
        Wants = [ "music-scrobbler@%i.service" ];
      };
      Service = {
        Type = "notify";
        ExecStart = "${mpdStart} %i";
        Restart = "on-failure";
        RuntimeDirectory = "music-%i";
        RuntimeDirectoryMode = "0700";
        StateDirectory = "${queueDirectory}/%i";
        StateDirectoryMode = "0700";
        UMask = "0077";
      };
    };

    "music-scrobbler@" = {
      Unit = {
        Description = "Last.fm scrobbler for music queue %i";
        After = [ "music-mpd@%i.service" ];
        BindsTo = [ "music-mpd@%i.service" ];
        PartOf = [ "music-mpd@%i.service" ];
        ConditionPathExists = lastfmConfig;
      };
      Service = {
        ExecStart = "${scrobblerStart} %i";
        WorkingDirectory = "%S/${queueDirectory}/%i";
        Restart = "on-failure";
        RestartSec = "15s";
        UMask = "0077";
      };
    };
  };
}
