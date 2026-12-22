import re
import sys
from array import array
from dataclasses import dataclass

from pywayland.client import Display

from protocols.river_xkb_config_v1 import RiverXkbConfigV1
from protocols.wlr_foreign_toplevel_management_unstable_v1 import (
    ZwlrForeignToplevelHandleV1,
    ZwlrForeignToplevelManagerV1,
)


def is_game(app_id):
    return re.fullmatch(r"dota2|steam_app_[0-9]+", app_id, re.IGNORECASE) is not None


@dataclass
class Window:
    app_id: str = ""
    active: bool = False
    focused_game: bool = False

    def set_app_id(self, window, app_id):
        self.app_id = app_id

    def set_state(self, window, states):
        self.active = ZwlrForeignToplevelHandleV1.state.activated in array("I", states)

    def done(self, window):
        self.focused_game = self.active and is_game(self.app_id)


@dataclass
class Keyboard:
    layout: int = 0
    numlock: bool = False
    keymap: object = None

    def set_layout(self, keyboard, index, name):
        self.layout = index

    def numlock_enabled(self, keyboard):
        self.numlock = True

    def numlock_disabled(self, keyboard):
        self.numlock = False

    def apply(self, keyboard, keymap):
        if self.keymap != keymap:
            # River resets layout and modifiers without updating the Caps Lock LED.
            keyboard.capslock_disable()
            keyboard.set_keymap(keymap)
            keyboard.set_layout_by_index(self.layout)
            if self.numlock:
                keyboard.numlock_enable()
            self.keymap = keymap


def watch(display, desktop_path, game_path):
    globals_by_name = {}
    windows = {}
    keyboards = {}

    def add_global(registry, name, interface, version):
        globals_by_name[interface] = name

    def add_window(manager, window):
        state = windows[window] = Window()
        window.dispatcher["app_id"] = state.set_app_id
        window.dispatcher["state"] = state.set_state
        window.dispatcher["done"] = state.done
        window.dispatcher["closed"] = close_window

    def close_window(window):
        del windows[window]
        window.destroy()

    def add_keyboard(config, keyboard):
        state = keyboards[keyboard] = Keyboard()
        keyboard.dispatcher["layout"] = state.set_layout
        keyboard.dispatcher["numlock_enabled"] = state.numlock_enabled
        keyboard.dispatcher["numlock_disabled"] = state.numlock_disabled
        keyboard.dispatcher["removed"] = remove_keyboard

    def remove_keyboard(keyboard):
        del keyboards[keyboard]
        keyboard.destroy()

    registry = display.get_registry()
    registry.dispatcher["global"] = add_global
    display.roundtrip()

    def bind(interface):
        return registry.bind(globals_by_name[interface.name], interface, 1)

    manager = bind(ZwlrForeignToplevelManagerV1)
    manager.dispatcher["toplevel"] = add_window
    config = bind(RiverXkbConfigV1)
    config.dispatcher["xkb_keyboard"] = add_keyboard

    def load_keymap(path):
        ready = False

        def success(keymap):
            nonlocal ready
            ready = True

        with open(path, "rb") as file:
            keymap = config.create_keymap(
                file.fileno(), RiverXkbConfigV1.keymap_format.text_v2
            )
        keymap.dispatcher["success"] = success
        keymap.dispatcher["failure"] = lambda obj, error: print(error, file=sys.stderr)
        display.roundtrip()
        if not ready:
            raise RuntimeError(f"River could not load {path}")
        return keymap

    desktop = load_keymap(desktop_path)
    game = load_keymap(game_path)

    while True:
        keymap = game if any(w.focused_game for w in windows.values()) else desktop
        for keyboard, state in keyboards.items():
            state.apply(keyboard, keymap)
        display.dispatch(block=True)


if __name__ == "__main__":
    with Display() as display:
        watch(display, *sys.argv[1:])
