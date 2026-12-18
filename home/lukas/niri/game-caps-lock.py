import json
import re
import subprocess
import sys


def watch(niri, desktop_config, gaming_config, game_ids):
    def message(*args):
        return json.loads(
            subprocess.check_output([niri, "msg", "--json", *args], timeout=5)
        )

    def action(*args):
        subprocess.run([niri, "msg", "action", *args], check=True, timeout=5)

    window_events = {
        "WindowsChanged",
        "WindowOpenedOrChanged",
        "WindowClosed",
        "WindowFocusChanged",
    }
    loaded_config = None
    requested_config = None
    previous_layout = None
    ready = False

    with subprocess.Popen(
        [niri, "msg", "--json", "event-stream"], stdout=subprocess.PIPE, text=True
    ) as stream:
        try:
            for line in stream.stdout:
                event = json.loads(line)
                if "ConfigLoaded" in event:
                    ready = True
                    if requested_config is not None:
                        if event["ConfigLoaded"]["failed"]:
                            raise RuntimeError(f"Niri could not load {requested_config}")
                        if message("keyboard-layouts")["current_idx"] != previous_layout:
                            action("switch-layout", str(previous_layout))
                        loaded_config = requested_config
                        requested_config = None
                        print(f"Loaded {loaded_config}", flush=True)
                elif not ready or requested_config is not None or window_events.isdisjoint(event):
                    continue

                window = message("focused-window")
                app_id = ((window or {}).get("app_id") or "").lower()
                gaming = app_id in game_ids or re.fullmatch(r"steam_app_\d+", app_id)
                config = gaming_config if gaming else desktop_config
                if config != loaded_config:
                    previous_layout = message("keyboard-layouts")["current_idx"]
                    action("load-config-file", "--path", config)
                    requested_config = config
        finally:
            stream.terminate()
    raise RuntimeError("Niri event stream disconnected")


if __name__ == "__main__":
    niri, desktop_config, gaming_config, *game_ids = sys.argv[1:]
    watch(niri, desktop_config, gaming_config, set(game_ids))
