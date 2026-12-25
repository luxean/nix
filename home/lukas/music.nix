{ config, lib, pkgs, ... }:

let
  extraQueues = [ "2" "3" ];
  queues = [ "1" ] ++ extraQueues;
  partition = queue: if queue == "1" then "default" else queue;
  socket = "${config.services.mpd.dataDir}/socket";
  lastfmConfig = "${config.xdg.configHome}/music/lastfm.conf";

  mpdas = pkgs.mpdas.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./patches/mpdas-partition.patch ];
  });

  scrobbler = pkgs.writeShellScript "mpdas-start" ''
    set -eu
    # mpdas stores offline scrobbles in $HOME/.mpdascache.
    export HOME="$STATE_DIRECTORY"
    exec ${lib.getExe mpdas} -c <(
      ${pkgs.coreutils}/bin/cat ${lib.escapeShellArg lastfmConfig}
      printf '\nhost = %s\npartition = %s\n' ${lib.escapeShellArg socket} "$1"
    )
  '';
in
{
  home.activation.createMusicDirectory = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run mkdir -p ${lib.escapeShellArg config.xdg.userDirs.music}
  '';

  services.mpd = {
    enable = true;
    network.listenAddress = socket;
    extraConfig = ''
      auto_update "yes"
      restore_paused "yes"
      zeroconf_enabled "no"

      ${lib.concatMapStringsSep "\n" (name: ''
        partition {
          name "${name}"
        }
      '') extraQueues}

      ${lib.concatMapStringsSep "\n" (name: ''
        audio_output {
          type "pulse"
          name "rmpc ${name}"
          mixer_type "software"
        }
      '') queues}
    '';
  };

  systemd.user.services = {
    mpd = {
      Unit.Wants = map (queue: "mpdas@${partition queue}.service") queues;
      Service = {
        Restart = "on-failure";
        UMask = "0077";
        # MPD starts with all outputs on default and restores moved outputs as disabled.
        ExecStartPost = lib.concatMap (name:
          let
            mpc = "${lib.getExe pkgs.mpc} --host ${socket} --partition ${name}";
          in [
            ''${mpc} moveoutput "rmpc ${name}"''
            ''${mpc} enable "rmpc ${name}"''
          ]
        ) extraQueues;
      };
    };

    "mpdas@" = {
      Unit = {
        Description = "Last.fm scrobbler for MPD partition %i";
        ConditionPathExists = lastfmConfig;
        After = [ "mpd.service" ];
        BindsTo = [ "mpd.service" ];
        PartOf = [ "mpd.service" ];
      };
      Service = {
        ExecStart = "${scrobbler} %i";
        StateDirectory = "mpdas/%i";
        StateDirectoryMode = "0700";
        UMask = "0077";
        # mpdas prints the Last.fm session key to stdout.
        StandardOutput = "null";
        StandardError = "journal";
        Restart = "on-failure";
        RestartSec = "15s";
      };
    };
  };

  programs.rmpc.enable = true;
  xdg.configFile."rmpc/config.ron".source = pkgs.replaceVars ./rmpc.ron {
    inherit socket;
    partitionKeys = lib.concatMapStringsSep "\n            " (queue:
      ''"g${queue}": Partition(name: "${partition queue}"),''
    ) queues;
  };
  xdg.configFile."rmpc/themes/partitions.ron".source = pkgs.replaceVars ./rmpc-theme.ron {
    shortcuts = lib.concatMapStringsSep "  " (queue: "g${queue}") queues;
  };
}
