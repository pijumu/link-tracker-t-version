#!/usr/bin/env python3
"""Real HTTP checks against the running stack. No third-party Python packages."""
import argparse
import base64
import json
from pathlib import Path
import time
import urllib.error
import urllib.request
import uuid

parser = argparse.ArgumentParser()
parser.add_argument('--expect-db-failure', action='store_true')
parser.add_argument('--read-only', action='store_true')
parser.add_argument('--broker-only', action='store_true')
args = parser.parse_args()
env = dict(line.split('=', 1) for line in Path('.env').read_text().splitlines() if line and not line.startswith('#'))
base = 'http://127.0.0.1:' + env.get('WEB_PORT', '8080')
auth = base64.b64encode((env['WEB_USER'] + ':' + env['WEB_PASSWORD']).encode()).decode()

def request(path, method='GET', payload=None, expected=200, authenticated=True):
    headers = {'Content-Type': 'application/json'}
    if authenticated:
        headers['Authorization'] = 'Basic ' + auth
    req = urllib.request.Request(base + '/api' + path, method=method, headers=headers,
                                 data=json.dumps(payload).encode() if payload is not None else None)
    try:
        response = urllib.request.urlopen(req, timeout=35)
    except urllib.error.HTTPError as error:
        response = error
    with response:
        data = response.read().decode()
        assert response.status == expected, f'{method} {path}: expected {expected}, got {response.status}: {data[:300]}'
        return json.loads(data) if data and response.headers.get('Content-Type', '').startswith('application/json') else None

if args.expect_db_failure:
    # A tag filter bypasses Redis, so this must exercise a real SQL SELECT.
    request('/links?tags=firewall-proof', expected=500)
    print('PASS: database access fails while the firewall rule is disabled')
    raise SystemExit
if args.read_only:
    for attempt in range(20):
        try:
            request('/links?tags=firewall-proof')
            break
        except (AssertionError, OSError):
            if attempt == 19:
                raise
            time.sleep(1)
    print('PASS: uncached SELECT after firewall / database recovery')
    raise SystemExit

request('/hello', expected=401, authenticated=False)
assert request('/hello')['message'] == 'Hello from Link Tracker'
request('/workspace', 'POST', {})
url = 'https://github.com/demo/check-' + uuid.uuid4().hex[:12]
created = False
try:
    request('/links', 'POST', {'url': url, 'tags': ['check'], 'filters': []})
    created = True
    links = request('/links')['links']
    item = next(link for link in links if link['url'] == url)
    assert request('/cache')['present']
    assert request('/links')['links'] == links  # A second read deserializes the Redis entry.
    if not args.broker_only:
        request('/links', 'POST', {'url': url}, expected=409)
        request('/links', 'POST', {'url': 'http://127.0.0.1/private'}, expected=400)
        request('/links/' + str(item['id']) + '/tags', 'PUT', {'tags': ['updated']})
        updated = request('/links?tags=updated')['links']
        assert any(link['id'] == item['id'] and link['tags'] == ['updated'] for link in updated)
        print('PASS: auth, INSERT, SELECT, UPDATE, validation, Redis write/read/invalidation')
    # Retry only in the failure-injection test, while Kafka is electing a leader.
    for attempt in range(6 if args.broker_only else 1):
        try:
            receipt = request('/events/' + str(item['id']), 'POST', {})
            assert receipt['published']
            break
        except AssertionError:
            if not args.broker_only or attempt == 5:
                raise
            time.sleep(3)
    for attempt in range(60):
        if any(url in event for event in request('/notifications')):
            break
        time.sleep(1)
    else:
        raise AssertionError('Kafka event did not reach the consumer within 60 seconds')
    print('PASS: Kafka publish acknowledgement and consumer delivery')
finally:
    if created:
        request('/links', 'DELETE', {'url': url})
        assert all(link['url'] != url for link in request('/links')['links'])
        print('PASS: DELETE and cache invalidation')
