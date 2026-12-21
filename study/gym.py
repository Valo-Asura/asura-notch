"""Use openGym's read-only calendar. Keep the URL in the desktop keyring."""
import datetime as dt
import http.client
import re
import subprocess
import urllib.parse

KEY = ['application','asura-study','service','opengym-calendar']


def secret(action, link=''):
    cmd = ['/usr/bin/secret-tool',action]
    if action == 'store':
        cmd += ['--label=Asura Study • openGym calendar']
    result = subprocess.run(cmd+KEY, input=link, capture_output=True, text=True, timeout=30)
    if result.returncode and action != 'lookup':
        raise ValueError('Keyring unavailable. Unlock the desktop keyring.')
    return result.stdout.strip()


def parse(raw):
    if 'BEGIN:VCALENDAR' not in raw or 'END:VCALENDAR' not in raw:
        raise ValueError('Expected an openGym calendar.')
    totals, plans = {}, {}
    for event in re.findall(r'BEGIN:VEVENT(.*?)END:VEVENT',re.sub(r'\r?\n[ \t]','',raw),re.S):
        fields = dict(re.findall(r'(?m)^(DTSTART|DTEND|SUMMARY)(?:;[^:\r\n]*)?:([^\r\n]*)',event))
        start = fields.get('DTSTART','')
        if len(start)==8:
            day = str(dt.date.fromisoformat(start))
            plans.setdefault(day, []).append(fields.get('SUMMARY','Gym')[:60])
        elif start and fields.get('DTEND'):
            a,b = (dt.datetime.fromisoformat(fields[k]).astimezone() for k in ('DTSTART','DTEND'))
            day = str(a.date())
            totals[day] = totals.get(day,0)+max(0,round((b-a).total_seconds()/60))
    return totals, plans


def fetch(link):
    uri = urllib.parse.urlsplit(link.strip())
    if (uri.scheme not in ('https','webcal','http') or not uri.hostname or uri.username is not None
        or uri.query or uri.fragment or not re.fullmatch(r'/api/calendar/ogt_[a-zA-Z0-9_-]+\.ics',uri.path)):
        raise ValueError('Use the calendar feed link from openGym.')
    if uri.scheme == 'http' and uri.hostname not in ('localhost','127.0.0.1','::1'):
        raise ValueError('Use HTTPS for a remote server or localhost for your own PC.')
    conn = (http.client.HTTPConnection if uri.scheme == 'http' else http.client.HTTPSConnection)(
        uri.hostname, uri.port, timeout=8)
    try:
        conn.request('GET', uri.path, headers={'Accept':'text/calendar'})
        response = conn.getresponse()
        if response.status != 200:
            raise ValueError(f'Calendar returned HTTP {response.status}. Check the link.')
        return parse(response.read(2_000_000).decode('utf-8'))
    finally:
        conn.close()
