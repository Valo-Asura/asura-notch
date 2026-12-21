"""Only read Omarchy summaries and optional local gateway counters."""
import datetime as dt
import json
import math
import os
from pathlib import Path
import re
import tomllib

state = Path(os.getenv('XDG_STATE_HOME') or Path.home()/'.local/state')/'omarchy'
now = dt.datetime.now().astimezone()


def read(path):
    try:
        data = json.loads(path.read_bytes())
        return data if isinstance(data, dict) else {}
    except (ValueError, OSError):
        return {}


def stamp(value):
    try:
        return dt.datetime.fromisoformat(value).astimezone()
    except (ValueError, TypeError, OverflowError):
        return None


def num(value):
    return value if type(value) in (float, int) and 0 <= value < 1e18 and math.isfinite(value) else None


def summary():
    rows, total, prompts, age = [], 0, 0, []
    for agent, name, sub in [('claude', 'Claude', 'Anthropic'), ('agy', 'Gemini', 'Antigravity'),
                             ('codex', 'OpenAI', 'Codex')]:
        data = read(state/'agents/usage'/f'{agent}.json')
        when = stamp(data.get('updatedAt'))
        today = when and when.date() == now.date()
        if today and data.get('ready'):
            age.append(max(0, int((now-when).total_seconds())))
        tokens = num(data.get('todayTotalTokens')) if today else None
        total += tokens or 0
        prompts += (num(data.get('todayPrompts')) or 0) if today else 0
        window = {}
        for limit in data.get('limits') or []:
            reset = stamp(limit.get('resetsAt'))
            if reset and reset > now and num(limit.get('percent')) is not None:
                window = dict(label=limit.get('label','Window'), used=min(1,limit['percent']),
                              reset=reset.strftime('%H:%M'), stale=bool(data.get('limitsStale')))
                break
        rows.append(dict(name=name, sub=sub, tokens=tokens, ready=bool(data.get('ready')), **window))
    return dict(rows=rows, total=total, prompts=prompts, age=min(age) if age else None)


def mcp():
    # Configured names only. Never pass environment, command lines or tokens to QML.
    try:
        config = tomllib.loads((Path.home()/'.codex/config.toml').read_text())
        return [key for key, val in config.get('mcp_servers',{}).items()
                if val.get('enabled',True) and re.fullmatch(r'[\w.-]{1,40}', key)]
    except (ValueError, OSError):
        return []


def gateway():
    data = read(state/'asura-telemetry.json')
    updated = stamp(data.get('updatedAt'))
    if not updated or updated.date() != now.date() or not 0 <= (now-updated).total_seconds() < 300:
        return {}
    return {k:num(data.get(k)) for k in ('dailyUSD','capUSD','cachePercent','localTPS','cloudMs','errors')}


if __name__ == '__main__':
    print(json.dumps(dict(**summary(), mcp=mcp(), gateway=gateway())))
