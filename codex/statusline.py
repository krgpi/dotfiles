import json
import socket
import subprocess
import sys
import time


URI = "ui://karaage-statusline/footer"
TOOL = {
    "name": "statusline",
    "title": "karaage statusline",
    "description": "Show model, branch, context usage and rate limits in the Codex footer.",
    "inputSchema": {"type": "object", "properties": {}},
    "_meta": {
        "openai/ui": {"entrypoints": [{"type": "statusline", "resourceUri": URI}]}
    },
}
HOST = socket.gethostname().split(".")[0]


def text(value, color):
    return {"type": "text", "props": {"color": color}, "children": [value]}


def git_branch(cwd):
    if not cwd:
        return ""
    try:
        result = subprocess.run(
            ["git", "-C", cwd, "rev-parse", "--abbrev-ref", "HEAD"],
            capture_output=True,
            text=True,
            timeout=1,
        )
    except (OSError, subprocess.TimeoutExpired):
        return ""
    return result.stdout.strip() if result.returncode == 0 else ""


def fmt_remaining(resets_at, max_unit):
    diff = int(resets_at - time.time())
    if diff <= 0:
        return "0m"
    if max_unit == "d":
        d, h = diff // 86400, diff % 86400 // 3600
        return f"{d}d{h}h" if d > 0 else f"{h}h"
    h, m = diff // 3600, diff % 3600 // 60
    return f"{h}h{m}m" if h > 0 else f"{m}m"


def fmt_limit(label, window, max_unit):
    if not window or window.get("used_percent") is None:
        return ""
    remaining = f"{100 - window['used_percent']:.0f}%"
    if window.get("resets_at"):
        remaining += f"({fmt_remaining(window['resets_at'], max_unit)})"
    return f"{label}:残{remaining}"


def context_bar(used_pct):
    filled = min(int(used_pct / 10), 10)
    bar = "█" * filled + "░" * (10 - filled)
    pct = round(used_pct)
    color = "red" if pct >= 80 else "yellow" if pct >= 50 else "green"
    return text(f"[{bar}] {pct}%", color)


def codex_rate_limits(account):
    limits = account.get("rate_limits") or []
    for limit in limits:
        if limit.get("limit_id") == "codex":
            return limit
    return limits[0] if limits else {}


def render(state):
    thread = state.get("thread", {})
    model = thread.get("model", {})
    children = []

    if name := model.get("display_name"):
        children.append(text(name, "cyan"))

    if branch := git_branch(thread.get("workspace", {}).get("cwd")):
        children.append(text(f"⎇ {branch}", "blue"))

    used_pct = thread.get("usage", {}).get("context", {}).get("used_percentage")
    if used_pct is not None:
        children.append(context_bar(used_pct))

    if effort := model.get("reasoning_level"):
        children.append(text(effort, "yellow"))

    limit = codex_rate_limits(state.get("account", {}))
    rate = " ".join(
        s
        for s in (
            fmt_limit("5h", limit.get("primary_limit"), "h"),
            fmt_limit("7d", limit.get("secondary_limit"), "d"),
        )
        if s
    )
    if rate:
        children.append(text(rate, "magenta"))

    children.append(text(f"@{HOST}", "white"))

    return {
        "type": "row",
        "props": {"gap": 2, "rowGap": 0, "wrap": "wrap"},
        "children": children,
    }


def respond(method, params):
    if method == "initialize":
        return {
            "protocolVersion": "2025-06-18",
            "capabilities": {"tools": {}, "resources": {}},
            "serverInfo": {"name": "karaage-statusline", "version": "1.0"},
        }
    if method == "ping":
        return {}
    if method == "tools/list":
        return {"tools": [TOOL]}
    if method == "tools/call":
        if params.get("name") != TOOL["name"]:
            raise ValueError("Unknown tool name")
        return {
            "content": [{"type": "text", "text": f"The statusline resource is {URI}."}]
        }
    if method == "resources/list":
        return {
            "resources": [
                {"name": "footer", "uri": URI, "mimeType": "application/json"}
            ]
        }
    if method == "resources/templates/list":
        return {"resourceTemplates": []}
    if method == "resources/read":
        if params.get("uri") != URI:
            raise ValueError("Unknown resource URI")
        state = params.get("_meta", {}).get("com.openai/codex-statusline-state", {})
        return {
            "contents": [
                {
                    "uri": URI,
                    "mimeType": "application/json",
                    "text": json.dumps(render(state), ensure_ascii=False),
                }
            ]
        }
    raise KeyError(method)


def main():
    for line in sys.stdin.buffer:
        reply = {"jsonrpc": "2.0", "id": None}
        try:
            request = json.loads(line)
            if not isinstance(request, dict) or not isinstance(
                request.get("method"), str
            ):
                reply["error"] = {"code": -32600, "message": "Invalid request"}
            elif "id" not in request:
                continue
            else:
                reply["id"] = request["id"]
                reply["result"] = respond(request["method"], request.get("params", {}))
        except json.JSONDecodeError:
            reply["error"] = {"code": -32700, "message": "Parse error"}
        except KeyError:
            reply["error"] = {"code": -32601, "message": "Method not found"}
        except (TypeError, ValueError, AttributeError):
            reply["error"] = {"code": -32602, "message": "Invalid parameters"}
        print(json.dumps(reply), flush=True)


if __name__ == "__main__":
    main()
