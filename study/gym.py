"""Use openGym's read-only calendar. Keep the URL in the desktop keyring."""
import datetime as dt
import http.client
import re
import subprocess
import urllib.parse

# Attributes used by secret-tool to store/lookup the openGym feed URL in the desktop keyring.
KEY = ['application','asura-study','service','opengym-calendar']


# Run /usr/bin/secret-tool for lookup, store, or clear without putting the secret in argv.
def secret(action, link=''):
    cmd = ['/usr/bin/secret-tool',action]
    if action == 'store':
        cmd += ['--label=Asura Study • openGym calendar']
    # Feed the link over stdin so it never shows up in process lists (ps / /proc).
    result = subprocess.run(cmd+KEY, input=link, capture_output=True, text=True, timeout=30)
    # A missing entry on lookup simply returns '' instead of raising an error.
    if result.returncode and action != 'lookup':
        raise ValueError('Keyring unavailable. Unlock the desktop keyring.')
    return result.stdout.strip()


# Parse an iCalendar (.ics) feed into (completed minutes by day, planned workout titles by day).
def parse(raw):
    if 'BEGIN:VCALENDAR' not in raw or 'END:VCALENDAR' not in raw:
        raise ValueError('Expected an openGym calendar.')
    totals, plans = {}, {}
    # First unfold RFC 5545 line continuations (CRLF/LF followed by space or tab).
    for event in re.findall(r'BEGIN:VEVENT(.*?)END:VEVENT',re.sub(r'\r?\n[ \t]','',raw),re.S):
        fields = dict(re.findall(r'(?m)^(DTSTART|DTEND|SUMMARY)(?:;[^:\r\n]*)?:([^\r\n]*)',event))
        start = fields.get('DTSTART','')
        # All-day YYYYMMDD events represent planned workouts.
        if len(start)==8:
            day = str(dt.date.fromisoformat(start))
            plans.setdefault(day, []).append(fields.get('SUMMARY','Gym')[:60])
        # Timed events with DTEND contribute finished workout duration in minutes.
        elif start and fields.get('DTEND'):
            a,b = (dt.datetime.fromisoformat(fields[k]).astimezone() for k in ('DTSTART','DTEND'))
            day = str(a.date())
            totals[day] = totals.get(day,0)+max(0,round((b-a).total_seconds()/60))
    return totals, plans


# Validate and fetch the private openGym ICS feed (HTTPS remotely, HTTP allowed only on loopback).
def fetch(link):
    uri = urllib.parse.urlsplit(link.strip())
    # Restrict scheme, path format, and disallow embedded creds/query/fragment to avoid SSRF surprises.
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
        # Cap response size at 2 MB so a broken endpoint cannot exhaust memory.
        return parse(response.read(2_000_000).decode('utf-8'))
    finally:
        conn.close()
