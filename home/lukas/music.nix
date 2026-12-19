{ config, lib, pkgs, ... }:

let
  musicDirectory = config.xdg.userDirs.music;
  queueDirectory = "music-queues";
  queueNamePattern = "^[a-zA-Z0-9][a-zA-Z0-9_-]{0,31}$";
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
            queue="''${directory##*/}"
            if [[ "$queue" =~ ${queueNamePattern} ]]; then
              printf '%s\n' "$queue"
            fi
          done
          exit 0
          ;;
      esac

      queue="''${1-main}"
      if [[ ! "$queue" =~ ${queueNamePattern} ]]; then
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

  musicMenu = pkgs.writeShellApplication {
    name = "music-menu";
    runtimeInputs = [
      config.programs.foot.package
      config.programs.fuzzel.package
      pkgs.mpc
      pkgs.systemd
      music
    ];
    text = ''
      pick() {
        fuzzel --dmenu --index --only-match --minimal-lines --width 72 --prompt "$1"
      }

      queues=(main)
      while IFS= read -r queue; do
        if [[ "$queue" != main ]]; then
          queues+=("$queue")
        fi
      done < <(music --list)

      entries=()
      active_queues=()
      active_entries=()
      for queue in "''${queues[@]}"; do
        socket="$XDG_RUNTIME_DIR/music-$queue/mpd.sock"
        entry="$queue · Stopped"
        if [[ -S "$socket" ]] && state=$(mpc --host "$socket" status '%state%' 2>/dev/null); then
          entry="$queue · Idle"
          case "$state" in
            playing) entry="$queue · Playing" ;;
            paused) entry="$queue · Paused" ;;
          esac
          if track=$(mpc --host "$socket" --format '[[%artist% — ]%title%]|[%file%]' current 2>/dev/null) && [[ -n "$track" ]]; then
            entry+=" · ''${track//[[:cntrl:]]/ }"
          fi
          active_queues+=("$queue")
          active_entries+=("$entry")
        fi
        entries+=("$entry")
      done

      new_index="''${#entries[@]}"
      entries+=("New queue…")
      stop_index="''${#entries[@]}"
      if (( ''${#active_queues[@]} > 0 )); then
        entries+=("Stop queue…")
      fi

      selection=$(printf '%s\n' "''${entries[@]}" | pick 'Music › ') || exit 0
      case "$selection" in
        "$new_index")
          prompt='New queue name › '
          while true; do
            queue=$(fuzzel --dmenu --width 72 --prompt-only "$prompt" </dev/null) || exit 0
            if [[ "$queue" =~ ${queueNamePattern} ]]; then
              break
            fi
            prompt='Use 1–32 letters or digits, with hyphens or underscores › '
          done
          ;;
        "$stop_index")
          selection=$(printf '%s\n' "''${active_entries[@]}" | pick 'Stop queue › ') || exit 0
          exec systemctl --user stop "music-mpd@''${active_queues[selection]}.service"
          ;;
        *)
          queue="''${queues[selection]}"
          ;;
      esac

      exec foot --title "Music · $queue" music "$queue"
    '';
  };
in
{
  home.packages = [ music ];

  xdg.desktopEntries.music = {
    name = "Music";
    comment = "Open and manage local music queues";
    exec = lib.getExe musicMenu;
    icon = "multimedia-audio-player";
    categories = [ "AudioVideo" "Audio" "Player" ];
  };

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
