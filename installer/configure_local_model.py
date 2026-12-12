#!/usr/bin/env python3
"""Configure a first local model without replacing an existing pet profile."""
import json
import os
from pathlib import Path
import sys

if len(sys.argv) != 2:
    raise SystemExit('Usage: configure_local_model.py MODEL')
state = Path(os.environ.get('XDG_STATE_HOME', Path.home() / '.local/state')) / 'chibi-pet'
state.mkdir(mode=0o700, parents=True, exist_ok=True)
selection = state / 'selection.json'
connection = state / 'model_connection.json'
if selection.exists() or selection.is_symlink() or connection.exists() or connection.is_symlink():
    print('Existing pet backend settings preserved; select the local model in the panel.')
    raise SystemExit(0)
url = 'http://127.0.0.1:11434/v1'
items = [(connection, {'url': url, 'profiles': {url: {'model': sys.argv[1], 'key': ''}}}),
         (selection, {'selected_backend': 'direct', 'cwd': str(Path.home())})]
created = []
try:
    for path, data in items:
        fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        created.append(path)
        with os.fdopen(fd, 'w') as stream:
            json.dump(data, stream)
            stream.write('\n')
except BaseException:
    for path in created:
        path.unlink(missing_ok=True)
    raise
print('Local Ollama model configured for the pet.')
