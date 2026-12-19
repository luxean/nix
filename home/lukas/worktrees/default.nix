{ config, lib, pkgs, ... }:

let
  repository = "${config.home.homeDirectory}/projects/nix";
  cleanup = pkgs.writeShellApplication {
    name = "nix-clean-merged-worktrees";
    runtimeInputs = [ pkgs.gh pkgs.git pkgs.python3 ];
    text = ''
      exec python3 ${./clean-merged-worktrees.py} ${lib.escapeShellArg repository} "$@"
    '';
  };
in
{
  home.packages = [ cleanup ];

  systemd.user.services.nix-clean-merged-worktrees = {
    Unit = {
      Description = "Remove clean worktrees for merged Nix pull requests";
      ConditionPathIsDirectory = "${repository}/.git";
    };
    Service = {
      Type = "oneshot";
      Environment = "GH_PROMPT_DISABLED=1";
      ExecStart = "${lib.getExe cleanup} --apply";
      TimeoutStartSec = "2min";
    };
  };

  systemd.user.timers.nix-clean-merged-worktrees = {
    Unit.Description = "Check for merged Nix worktrees every 30 minutes";
    Timer = {
      OnCalendar = "*:0/30";
      Persistent = true;
    };
    Install.WantedBy = [ "timers.target" ];
  };
}
