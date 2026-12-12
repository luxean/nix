import json
import sys
from datetime import datetime


URI = "ui://codex-statusline/footer"
TOOL = {
    "name": "statusline",
    "title": "Context and limit resets",
    "description": "Provides the Codex terminal footer.",
    "inputSchema": {"type": "object", "properties": {}},
    "annotations": {"readOnlyHint": True, "openWorldHint": False},
    "_meta": {
        "openai/ui": {"entrypoints": [{"type": "statusline", "resourceUri": URI}]}
    },
}


def segment(text, color):
    return {"type": "text", "props": {"color": color}, "children": [text]}


def render(state):
    thread = state.get("thread", {})
    context = thread.get("usage", {}).get("context", {})
    items = []
    if context.get("used_percentage") is not None:
        items.append(segment(f"Context {context['used_percentage']}% used", "status-usage"))

    today = datetime.now().date()
    for snapshot in state.get("account", {}).get("rate_limits", []):
        for key in ("primary_limit", "secondary_limit"):
            window = snapshot.get(key)
            if window is None:
                continue
            minutes = window.get("window_minutes")
            label = {300: "5h", 10080: "Weekly"}.get(minutes)
            if label is None:
                label = f"{minutes}m" if minutes is not None else "Limit"
            remaining = max(0, 100 - window["used_percent"])
            text = f"{label} {remaining:.0f}% left"
            if window.get("resets_at") is not None:
                reset = datetime.fromtimestamp(window["resets_at"])
                stamp = "%H:%M" if reset.date() == today else "%a %d %b %H:%M"
                text += f" (reset {reset:{stamp}})"
            items.append(segment(text, "status-limit"))

    model = thread.get("model", {})
    if name := model.get("display_name"):
        effort = model.get("reasoning_level")
        items.append(segment(f"{name} {effort}" if effort else name, "status-model"))

    return {"type": "row", "props": {"gap": 2, "wrap": "wrap"}, "children": items}


def respond(method, params):
    if method == "initialize":
        return {
            "protocolVersion": "2025-06-18",
            "capabilities": {"tools": {}, "resources": {}},
            "serverInfo": {"name": "codex-statusline", "version": "1.0"},
        }
    if method == "ping":
        return {}
    if method == "tools/list":
        return {"tools": [TOOL]}
    if method == "tools/call" and params.get("name") == TOOL["name"]:
        return {"content": [{"type": "text", "text": f"Footer resource: {URI}"}]}
    if method == "resources/list":
        return {"resources": [{"name": "footer", "uri": URI, "mimeType": "application/json"}]}
    if method == "resources/templates/list":
        return {"resourceTemplates": []}
    if method == "resources/read":
        if params.get("uri") != URI:
            raise ValueError("Unknown resource URI")
        state = params.get("_meta", {}).get("com.openai/codex-statusline-state", {})
        return {
            "contents": [{"uri": URI, "mimeType": "application/json", "text": json.dumps(render(state))}]
        }
    raise NotImplementedError(method)


def main():
    for line in sys.stdin:
        response = {"jsonrpc": "2.0", "id": None}
        try:
            request = json.loads(line)
            if not isinstance(request, dict) or not isinstance(request.get("method"), str):
                response["error"] = {"code": -32600, "message": "Invalid request"}
            elif "id" not in request:
                continue
            else:
                response["id"] = request["id"]
                response["result"] = respond(request["method"], request.get("params", {}))
        except json.JSONDecodeError:
            response["error"] = {"code": -32700, "message": "Parse error"}
        except NotImplementedError:
            response["error"] = {"code": -32601, "message": "Method not found"}
        except (AttributeError, KeyError, TypeError, ValueError, OverflowError, OSError):
            response["error"] = {"code": -32602, "message": "Invalid parameters"}
        print(json.dumps(response), flush=True)


if __name__ == "__main__":
    main()
