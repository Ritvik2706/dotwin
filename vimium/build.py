#!/usr/bin/env python3
"""Puts vimium.css, keys.txt and search-engines.txt into vimium-options.json, for Vimium's Options > Restore."""
import json
from pathlib import Path

here = Path(__file__).parent
read = lambda name: (here / name).read_text()
options = {
    # Without this Vimium takes the file for a pre-2.0 backup, and Restore fails without a message
    'settingsVersion': '2.4.2',
    'keyMappings': read('keys.txt'),
    'searchEngines': read('search-engines.txt'),
    'userDefinedLinkHintCss': read('vimium.css'),
    'linkHintCharacters': 'asdfghjklewio',
    'scrollStepSize': 80,
    'hideUpdateNotifications': True,
    'newTabDestination': 'browserNewTabPage',
    'exclusionRules': [
        {'pattern': 'https?://mail.google.com/*', 'passKeys': ''},
        {'pattern': 'https?://docs.google.com/*', 'passKeys': ''},
        # YouTube's own fullscreen and mute; s still shows the hints
        {'pattern': 'https?://www.youtube.com/watch*', 'passKeys': 'fm'},
    ],
}
for key, value in options.items():   # the browser's limit for one synced setting
    assert len(key) + len(json.dumps(value)) <= 8192, f'{key} is too long'
(here / 'vimium-options.json').write_text(json.dumps(options, indent=2) + '\n')
