"""Markdown is the study database. Change only the checked line or session section."""
import datetime as dt
import os
from pathlib import Path
import re
import tempfile

def vault_path(home):
    config = home/'.config/asura-study/vault'
    if config.is_file():
        setting = config.read_text().strip()
        if setting:
            return Path(setting).expanduser().resolve()
    return home/'Documents/Brain'


NOTE = vault_path(Path.home())/'projects/asura-study.md'
GROUPS = ('Topics', 'DSA')


def resolve_vault_from_target(target):
    """Resolve the selected vault and require its projects note layout."""
    target = Path(target).absolute()
    config = Path.home()/'.config/asura-study/vault'
    try:
        if config.is_symlink():
            raise ValueError('Study vault config is symlinked.')
        if config.is_file():
            configured = Path(config.read_text().strip()).expanduser()
        else:
            configured = Path.home()/'Documents/Brain'
        vault = configured.resolve(strict=True)
    except (FileNotFoundError, OSError) as exc:
        raise ValueError('Selected study vault is unavailable.') from exc
    if not vault.is_dir() or vault.is_symlink() or not os.access(vault, os.W_OK):
        raise ValueError('Selected study vault is not a writable real directory.')
    if not target.is_relative_to(vault):
        raise ValueError('Study note resolves outside the selected vault.')
    return vault

DATE = r'\d{4}-\d{2}-\d{2}'


class Notebook:
    def __init__(self, path=NOTE):
        self.path = Path(path).absolute()
        if self.path.is_symlink():
            raise ValueError('Study note path must not be a symlink.')
        projects = self.path.parent
        if projects.is_symlink():
            raise ValueError('Vault projects directory must not be a symlink.')
        self.source = self.path.read_text()
        self.rows = {g: [] for g in GROUPS}
        self.minutes = {}
        self.end = None
        section = ''
        for i, line in enumerate(self.source.splitlines()):
            if line.startswith('## '):
                section = line[3:].strip()
            if section == 'Study sessions':
                self.end = i+1
                m = re.match(rf'- ({DATE}) \d\d:\d\d · (\d+) min', line)
                if m:
                    day, mins = m.groups()
                    self.minutes[day] = self.minutes.get(day, 0)+int(mins)
            task = re.match(r'^- \[([ xX])\] (.+)', line)
            if not task or section not in GROUPS:
                continue
            mark, body = task.groups()
            done = mark.lower() == 'x'
            date = re.search(rf' ✅ ({DATE})\s*$', body)
            fields = (body[:date.start()] if date else body).split(' · ')
            self.rows[section].append(dict(line=i, done=done, title=fields[0],
                                            fields=(fields[1:]+['','',''])[:3],
                                            date=date[1] if done and date else ''))

    def save(self, lines):
        text = re.sub(r'(?m)^updated: '+DATE+'$', 'updated: '+str(dt.date.today()), ''.join(lines), count=1)
        target = Path(self.path).absolute()
        vault = resolve_vault_from_target(target)
        projects = vault/'projects'
        if projects.is_symlink() or target.parent.is_symlink() or target.is_symlink():
            raise ValueError('Study note path is symlinked or outside the selected vault.')
        rel = target.relative_to(vault)
        if '..' in rel.parts:
            raise ValueError('Study note path must not contain parent traversal.')
        cur = vault
        for part in rel.parts:
            cur = cur/part
            if cur.is_symlink():
                raise ValueError('Study note path must not contain symlinks.')
        canonical_projects = projects.resolve(strict=False)
        canonical_target = target.resolve(strict=False)
        if not canonical_projects.is_relative_to(vault):
            raise ValueError('Study projects directory resolves outside the selected vault.')
        if not canonical_target.is_relative_to(canonical_projects):
            raise ValueError('Study note must be inside the vault projects directory.')
        if canonical_target == canonical_projects:
            raise ValueError('Study note must not replace the projects directory.')
        if not target.parent.is_dir():
            raise ValueError('Vault projects directory is unavailable.')
        fd, tmp_name = tempfile.mkstemp(dir=target.parent, prefix='.asura-note.', text=True)
        temp = Path(tmp_name)
        try:
            os.fchmod(fd, 0o600)
            with os.fdopen(fd,'w') as f:
                fd = None
                f.write(text)
                f.flush()
                os.fsync(f.fileno())
            if target.is_symlink() or target.read_text() != self.source:
                raise ValueError('Note changed in Obsidian. Please try again.')
            os.replace(temp, target)
        finally:
            if fd is not None:
                os.close(fd)
            temp.unlink(missing_ok=True)

    def toggle(self, group, index):
        row = self.rows[group][index]
        lines = self.source.splitlines(True)
        i = row['line']
        line = re.sub(r' ✅ '+DATE+r'\s*$', '', lines[i].rstrip('\n'))
        lines[i] = ('- [ ] ' if row['done'] else '- [x] ') + line[6:] + (
            '' if row['done'] else ' ✅ '+str(dt.date.today())) + ('\n' if lines[i].endswith('\n') else '')
        self.save(lines)

    def record(self, minutes):
        if self.end is None:
            raise ValueError('Restore the Study sessions heading in Obsidian.')
        lines = self.source.splitlines(True)
        at = self.end
        while at > 0 and not lines[at-1].strip():
            at -= 1
        lines.insert(at, ('' if lines[at-1].endswith('\n') else '\n')+
                     dt.datetime.now().strftime('- %Y-%m-%d %H:%M')+f' · {minutes} min\n')
        self.save(lines)

    def streak(self):
        dates = {r['date'] for r in self.rows['DSA']}
        day = dt.date.today()
        if str(day) not in dates:
            day -= dt.timedelta(days=1)
        count = 0
        while str(day) in dates:
            count += 1
            day -= dt.timedelta(days=1)
        return count


def advance(rows, start=0):
    for step in range(len(rows)):
        i = (start+step) % len(rows)
        if not rows[i]['done']:
            return i
    return -1


class StudyBook:
    """One selected Obsidian deck with the shared DSA list and session log."""
    def __init__(self, deck=None, main=NOTE):
        self.base = Notebook(main)
        self.cards = Notebook(deck) if deck else self.base
        self.rows = {'Topics': self.cards.rows['Topics'], 'DSA': self.base.rows['DSA']}
        self.source = (self.cards.path, self.cards.source, self.base.source)
        self.minutes = self.base.minutes

    def toggle(self, group, index):
        (self.cards if group == 'Topics' else self.base).toggle(group,index)

    def streak(self):
        return self.base.streak()


def decks(main=NOTE):
    if main.parent.is_symlink():
        return [None]
    root = main.parent/'python-fullstack'
    if root.is_symlink():
        return [None]
    choices = []
    for p in sorted(root.glob('[0-9][0-9]-*.md')):
        if p.is_file() and not p.is_symlink():
            choices.append(p)
    return choices + [None]


def next_deck(choices, current):
    for offset in range(1,len(choices)):
        path = choices[(current+offset)%len(choices)]
        if path and advance(Notebook(path).rows['Topics']) >= 0:
            return (current+offset)%len(choices)
    return current
