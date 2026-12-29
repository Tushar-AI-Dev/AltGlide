"""Per-user shortcuts shared by the unprivileged KDE client and dashboard."""
import json
import os
from pathlib import Path
import shutil
from tempfile import NamedTemporaryFile
from urllib.parse import urlsplit

CONFIG = Path.home() / '.config/zincwolf/actions.json'
ACTIONS = {'Folder': 'Folder', 'App': 'App', 'Web': 'Web', 'Mute': 'Mute', 'PlayPause': 'Play/Pause'}
DEFAULTS = (None, None, None, 'PlayPause', 'Mute')


def read_config(path):
    try:
        config = json.loads(path.read_text(encoding='utf-8'))
    except FileNotFoundError:
        return {}
    if not isinstance(config, dict):
        raise ValueError('Expected a JSON object in actions.json.')
    return config


def validate(item, check_exists=True):
    """Return an error for invalid assignments. A null button is intentionally inert."""
    if item is None or item in ('Mute', 'PlayPause'):
        return
    if not isinstance(item, dict):
        return 'Choose an action.'
    kind, label, target = (item.get(k, '') for k in ('kind', 'label', 'target'))
    if not isinstance(kind, str) or kind not in ACTIONS:
        return 'Choose an action.'
    if not isinstance(label, str) or not label.strip() or len(label) > 18 or not label.isprintable():
        return 'Enter a name between 1 and 18 characters.'
    if not isinstance(target, str) or not target.isprintable():
        return 'Enter a valid destination.'
    if 'args' in item and (kind != 'App' or not isinstance(item['args'], list) or
                           not all(isinstance(a, str) and '\x00' not in a for a in item['args'])):
        return 'Invalid app arguments.'
    if kind == 'Web':
        try:
            url = urlsplit(target)
            _ = url.port
            if (url.scheme in ('http', 'https') and url.hostname and url.username is None
                    and not any(c.isspace() for c in target) and '\\' not in target):
                return
        except ValueError:
            pass
        return 'Enter a full http:// or https:// address.'
    if kind in ('Folder', 'App'):
        path = Path(target)
        if not path.is_absolute():
            return 'Choose a full path.'
        if not check_exists:
            return
        if kind == 'Folder' and not path.is_dir():
            return 'Choose an existing folder.'
        if kind == 'App' and not (path.is_file() and
                (path.suffix == '.desktop' or os.access(path, os.X_OK))):
            return 'Choose an executable or a trusted .desktop launcher.'


def buttons_for(config):
    raw = config.get('buttons')
    if not isinstance(raw, list) or len(raw) != 5:
        return list(DEFAULTS)
    items = []
    for item in raw:
        # Keep user command arrays intact, including arguments, until that slot is edited.
        if isinstance(item, list) and item and all(isinstance(x, str) for x in item) and item[0]:
            items.append(item)
        else:
            items.append(None if validate(item, False) else item)
    return items


def editable(item):
    if not item:
        return {}
    if isinstance(item, list):
        return dict(kind='App', label=Path(item[0]).name[:18], target=shutil.which(item[0]) or item[0], args=item[1:])
    if isinstance(item, str):
        return dict(kind=item, label=ACTIONS[item], target='')
    return dict(item)


def save_buttons(path, items):
    if len(items) != 5:
        raise ValueError('Five slots are required.')
    # Preserve other gesture bindings, even if they changed while the editor was open.
    config = read_config(path)
    previous = buttons_for(config)
    for i, item in enumerate(items):
        if item != previous[i]:
            error = validate(item)
            if error:
                raise ValueError(f'Slot {i+1}: {error}')
    config['buttons'] = items
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    with NamedTemporaryFile(mode='w', encoding='utf-8', dir=path.parent, delete=False) as out:
        temp = Path(out.name)
        try:
            json.dump(config, out, indent=2, ensure_ascii=False)
            out.write('\n')
            out.flush()
            os.replace(temp, path)
        finally:
            temp.unlink(missing_ok=True)
