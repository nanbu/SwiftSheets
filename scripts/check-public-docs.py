#!/usr/bin/env python3
"""Offline checks for current support wording, fixture provenance and real HTML links. --self-test tests detection.

Archive metadata is checked separately by check-public-fixtures.py.
"""
import pathlib
import re
import sys
from html.parser import HTMLParser
from urllib.parse import unquote, urlsplit

ROOT = pathlib.Path(__file__).resolve().parents[1]

def current_major():
    """The major version of the code, read from the constant the release commit bumps."""
    source = (ROOT / 'Sources/SheetCore/SwiftSheetsInfo.swift').read_text()
    return int(re.search(r'static let version = "(\d+)\.', source).group(1))

def stale_policy(text, major):
    """Current-policy wording that names a major version other than the released one."""
    if re.search(r'SwiftSheets is pre-1\.0|API is still moving before 1\.0', text): return True
    return any(int(n) != major for n in re.findall(r'(?<![\w.])(\d+)\.x(?!\w)', text))

def current_part(name, text):
    """The implementation spec keeps dated records that rightly name old versions (its revision history and appendices),
    so only its statement of what receives security fixes is a current policy. The other files are current throughout."""
    if not name.endswith('.html'): return text
    return ' '.join(re.findall(r'Security fixes target[^.]*(?:\.x[^.]*)?\.', text))

class Links(HTMLParser):
    def __init__(self):
        super().__init__(); self.links = []; self.ids = []
    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if 'id' in a: self.ids.append(a['id'])
        if tag in ('a', 'img', 'script', 'link'):
            u = a.get('href') if tag in ('a', 'link') else a.get('src')
            if u: self.links.append(u)

def check():
    errors = []
    policy_files = [ROOT / x for x in ('README.md', 'CONTRIBUTING.md', 'SECURITY.md', 'docs/api-stability.md',
                                       'docs/implementation-spec.html')]
    major = current_major()
    for p in policy_files:
        text = current_part(p.name, p.read_text())
        if not text: errors.append(f'{p.relative_to(ROOT)}: the statement on security fixes was not found')
        if stale_policy(text, major): errors.append(f'{p.relative_to(ROOT)} states a policy for a version other than {major}.x')
    pages = sorted((ROOT / 'docs').glob('*.html'))
    if not pages: errors.append('No published HTML pages; cannot verify links')
    for p in pages:
        parser = Links(); parser.feed(p.read_text())
        if len(set(parser.ids)) != len(parser.ids): errors.append(f'{p.name}: duplicate HTML IDs')
        for link in parser.links:
            u = urlsplit(link)
            if u.scheme or u.netloc: continue
            target = p.parent / unquote(u.path) if u.path else p
            if not target.exists(): errors.append(f'{p.name}: missing local target {link}'); continue
            if u.fragment and target.suffix == '.html':
                q = Links(); q.feed(target.read_text())
                if unquote(u.fragment) not in q.ids: errors.append(f'{p.name}: missing anchor {link}')
    fixtures = sorted((ROOT / 'Tests/SwiftSheetsTests/Fixtures/numbers').glob('*.numbers'))
    if not fixtures: errors.append('No Numbers fixtures; cannot verify provenance')
    ledger = (ROOT / 'Tests/SwiftSheetsTests/Fixtures/numbers/PROVENANCE.md').read_text()
    names = re.findall(r'^\| `([^`]+\.numbers)` \|', ledger, re.M)
    if sorted(names) != [p.name for p in fixtures]: errors.append('Numbers provenance ledger differs from fixture set')
    return errors

if '--self-test' in sys.argv:
    assert stale_policy('The latest 1.x release.', 2)
    assert stale_policy('SwiftSheets is pre-1.0', 2)
    assert not stale_policy('The latest 2.x release.', 2)
    assert not stale_policy('The latest release. sheet1.xml, 10.2.x', 2)
    spec = '<td>as in 1.x.</td> Security fixes target the latest 1.x release, with no\nother branch. Frozen in 1.x.'
    assert current_part('spec.html', spec) == 'Security fixes target the latest 1.x release, with no\nother branch.'
    assert stale_policy(current_part('spec.html', spec), 2)
    assert not stale_policy(current_part('spec.html', spec.replace('latest 1.x', 'latest')), 2)
    p = Links(); p.feed('<pre>&lt;a href="Pictures/…"&gt;</pre><a href="index.html">link</a>')
    assert p.links == ['index.html']
    print('Public-document detector self-test passed')
else:
    errors = check()
    if errors: print('\n'.join(errors)); raise SystemExit(1)
    print('Current policies, HTML links and Numbers fixture provenance are consistent')
