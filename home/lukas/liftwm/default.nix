{ pkgs, ... }:

let
  screenshot = pkgs.writeShellApplication {
    name = "liftwm-screenshot";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.grim
      pkgs.slurp
      pkgs.wl-clipboard
    ];
    text = ''
      args=()
      case "$1" in
        region)
          geometry=$(slurp) || exit 0
          args=(-g "$geometry")
          ;;
        window)
          [[ -n "''${LIFTWM_FOCUSED_GEOMETRY:-}" ]] || exit 0
          args=(-g "$LIFTWM_FOCUSED_GEOMETRY")
          ;;
        screen) ;;
        *) exit 1 ;;
      esac

      dir="$HOME/pictures/screenshots"
      mkdir -p "$dir"
      file="$dir/$(date '+%Y-%m-%d %H-%M-%S').png"
      grim "''${args[@]}" "$file"
      wl-copy --type image/png < "$file"
    '';
  };
in
{
  home.packages = [
    pkgs.river-channel
    screenshot
  ];

  xdg.configFile = {
    "liftwm/init.lua".source = ./init.lua;
    "river/config.rh".source = ./config.rh;
    "xkb/rules/liftwm".text = ''
      ! include %S/evdev
      ! option = symbols
        liftwm:selenite = +liftwm(selenite):all
    '';
    "xkb/symbols/liftwm".text = ''
      partial modifier_keys
      xkb_symbols "selenite" {
          replace key <DELE> { type = "ONE_LEVEL", [ Home ] };
          replace key <LSGT> { type = "ONE_LEVEL", [ Shift_L ] };
          modifier_map Shift { <LSGT> };
      };
    '';
  };
}
