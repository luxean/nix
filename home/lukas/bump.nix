{ osConfig, pkgs, ... }:

let
  repo = "luxean/nix";

  liftBump = pkgs.writeShellApplication {
    name = "lift-bump";
    runtimeInputs = [
      osConfig.nix.package
      pkgs.coreutils
      pkgs.git
      pkgs.jq
      pkgs.openssh
    ];
    text = ''
      if (( $# )); then
        echo "Usage: lift-bump" >&2
        exit 2
      fi

      checkout=$(mktemp -d /tmp/lift-bump.XXXXXXXXXX)
      trap 'rm -rf -- "$checkout"' EXIT
      git clone --quiet --depth 1 --branch main git@github.com:${repo}.git "$checkout"
      cd "$checkout"

      nix flake update lift --refresh
      if git diff --quiet -- flake.lock; then
        echo "LiftWM is already up to date."
        exit 0
      fi

      nix flake check --no-update-lock-file
      rev=$(jq -er '.nodes.lift.locked.rev' flake.lock)
      git commit -m "chore: update LiftWM to ''${rev:0:12}" -- flake.lock
      git push origin HEAD:main
    '';
  };

  nixBump = pkgs.writeShellApplication {
    name = "nix-bump";
    runtimeInputs = [ osConfig.system.build.nixos-rebuild ];
    text = ''
      exec nixos-rebuild switch --sudo --refresh --flake github:${repo}/main "$@"
    '';
  };
in
{
  home.packages = [ liftBump nixBump ];
}
