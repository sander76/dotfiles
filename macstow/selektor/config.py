def open_in_vim(match: str) -> str:
    parts = match.split(":")
    match len(parts):
        case 1:
            return f"vim {parts[0]}"
        case 2:
            return f"vim +{parts[1]} {parts[0]}"
        case 3:
            return f"vim +call cursor({parts[1]},{parts[2]}) {parts[0]}"
    return f"vim {match}"


def open_in_pycharm(match: str) -> str:
    parts = match.split(":")
    match len(parts):
        case 1:
            return f"pycharm {parts[0]}"
        case 2:
            return f"pycharm --line {parts[1]} {parts[0]}"
        case 3:
            return f"pycharm --line {parts[1]} --column {parts[2]} {parts[0]}"
    return f"pycharm {match}"

match = {
    "python": {
        "regex": r"[\w./-]+\.py",
        "yank_action": lambda match: match,
        "return_action": lambda match: match,
        "open_actions": {
            "vim": {"key": "v", "action": open_in_vim },
            "pycharm": {"key": "p", "action": open_in_pycharm},
        },
    },
    "python-line": {
        "regex": r"[\w./-]+\.py:\d+",
        "yank_action": lambda match: match,
        "return_action": lambda match: match,
        "open_actions": {
            "vim": {"key": "v", "action":open_in_vim },
            "pycharm": {"key": "p", "action": open_in_pycharm},
        },
    },
    "python-test": {
        "regex": r"[\w./-]+\.py::[\w.-\[\]]+",
        "yank_action": lambda match: match,
        "return_action": lambda match: match,
        "open_actions": {"pytest":{"key":"p","action":lambda match: f'uv run pytest "{match}"'}},
        },
    "sha-hash": {
        "regex": r"[0-9a-fA-F]{40}",
        "yank_action": lambda match: match,
        "return_action": lambda match: match,
        "open_actions":{},
        },
}
