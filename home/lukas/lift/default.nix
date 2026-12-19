{ pkgs, ... }:

let
  # Kanshi 1.9 only globs make/model/serial and keeps a matching profile
  # even when a different monitor now matches its wildcard.
  kanshi = pkgs.kanshi.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      substituteInPlace main.c \
        --replace-fail 'strcmp(output->name, head->name)' 'fnmatch(output->name, head->name, 0)' \
        --replace-fail 'wl_list_remove(&head->link);' 'head->state->current_profile = NULL; wl_list_remove(&head->link);' \
        --replace-fail 'wl_list_insert(&state->heads, &head->link);' 'state->current_profile = NULL; wl_list_insert(&state->heads, &head->link);'
    '';
  });

  screenshot = pkgs.writeShellApplication {
    name = "lift-screenshot";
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
          [[ -n "''${LIFT_FOCUSED_GEOMETRY:-}" ]] || exit 0
          args=(-g "$LIFT_FOCUSED_GEOMETRY")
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
    kanshi
    pkgs.river-channel
    screenshot
  ];

  xdg.configFile = {
    "kanshi/config".source = ./kanshi.conf;
    "lift/init.lua".source = ./init.lua;
    "river/config.rh".source = ./config.rh;
    "xkb/rules/lift".text = ''
      ! include %S/evdev
      ! option = symbols
        lift:selenite = +lift(selenite):all
    '';
    "xkb/symbols/lift".text = ''
      partial modifier_keys
      xkb_symbols "selenite" {
          replace key <DELE> { type = "ONE_LEVEL", [ Home ] };
          replace key <LSGT> { type = "ONE_LEVEL", [ Shift_L ] };
          modifier_map Shift { <LSGT> };
      };
    '';
  };
}
