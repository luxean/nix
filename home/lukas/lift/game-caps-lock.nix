{ pkgs }:

let
  python = pkgs.python3.withPackages (ps: [ ps.pywayland ]);
  riverProtocols = "${pkgs.river}/share/river-protocols/stable";
in
pkgs.runCommand "lift-game-caps-lock" {
  nativeBuildInputs = [
    python
    pkgs.pkg-config
    pkgs.wayland-scanner
    pkgs.makeWrapper
    pkgs.libxkbcommon
  ];
} ''
  mkdir -p "$out/bin" "$out/lib" xkb/{rules,symbols}
  python -m pywayland.scanner -o "$out/lib/protocols" -i \
    ${pkgs.wayland-scanner}/share/wayland/wayland.xml \
    ${riverProtocols}/river-input-management-v1.xml \
    ${riverProtocols}/river-xkb-config-v1.xml \
    ${pkgs.wlr-protocols}/share/wlr-protocols/unstable/wlr-foreign-toplevel-management-unstable-v1.xml

  cat >xkb/rules/lift <<'EOF'
  ! include %S/evdev
  ! option = symbols
    lift:selenite = +lift(selenite):all
  EOF
  cat >xkb/symbols/lift <<'EOF'
  partial modifier_keys
  xkb_symbols "selenite" {
      replace key <DELE> { type = "ONE_LEVEL", [ Home ] };
      replace key <LSGT> { type = "ONE_LEVEL", [ Shift_L ] };
      modifier_map Shift { <LSGT> };
  };
  EOF

  compile_keymap() {
    xkbcli compile-keymap --format 2 --include "$PWD/xkb" --include-defaults \
      --rules lift --layout us,sk --variant ,qwerty --options "$1" > "$2"
    printf '\0' >> "$2"
  }
  options=grp:win_space_toggle,lift:selenite
  compile_keymap "caps:super,$options" "$out/lib/desktop.xkb"
  compile_keymap "$options" "$out/lib/game.xkb"

  cp ${./game-caps-lock.py} "$out/lib/game-caps-lock.py"
  makeWrapper ${python}/bin/python "$out/bin/lift-game-caps-lock" \
    --add-flags "$out/lib/game-caps-lock.py $out/lib/desktop.xkb $out/lib/game.xkb"
''
