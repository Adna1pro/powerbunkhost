#!/usr/bin/env python3
"""Adds Eniya's all-India stations to the app's stations file.

The app does not read stations from Firestore. It downloads
stations.v1.json from Firebase Hosting (see lib/services/station_index.dart)
and downloads it again only when version.json has a new number.

This script:
  1. reads the live stations.v1.json (a path, or the Hosting URL),
  2. reads Eniya's CSV (all-india-clean-candidates.csv),
  3. skips every CSV station within 100 m of a live station,
  4. maps the rest to the app's row format (id "pbin_...", src "pbin"),
  5. writes out/stations.v1.json and out/version.json.

Only the Python standard library is used. Run from the repo root:

  python3 tools/stations/merge_stations.py \
      --live https://powerbunk-7ba9e.web.app/stations.v1.json \
      --csv ~/Downloads/all-india-clean-candidates.csv \
      --out tools/stations/out

Then copy both files from the out folder into the folder you deploy
Hosting from, and run: firebase deploy --only hosting
"""

import argparse
import csv
import json
import math
import os
import re
import sys
import time
import urllib.request
from collections import defaultdict

DUP_KM = 0.1  # closer than 100 m to a live station = same station

# CSV connector name -> the names the app knows (Station._acTypes/_dcTypes).
CONNECTORS = {
    'CCS': 'CCS2',
    'CCS2': 'CCS2',
    'type2_combo': 'CCS2',
    'Type2': 'Type 2',
    'Type 2': 'Type 2',
    'Type 2 (Tethered Connector)': 'Type 2',
    'Type 2 (Socket Only)': 'Type 2',
    'Type1': 'Type 1',
    '3-pin/15A': '3-pin',
    'Bharat AC': 'Bharat AC-001',
    'Bharat AC-001': 'Bharat AC-001',
    'Bharat DC-001': 'Bharat DC-001',
    'DC (IS-17017-2-6)': 'Bharat DC-001',
    'CHAdeMO': 'CHAdeMO',
    'GB/T': 'GB/T',
    'LEV AC': 'LEV AC',
    'LEV DC': 'LEV DC',
    'Type6': 'Type 6',
    'IEC-60309': 'IEC 60309',
    'Industrial Socket': 'IEC 60309',
    'IEC-AC': 'IEC 60309',
}
SKIP_CONNECTORS = {'Others', 'others', None, ''}


def km(lat1, lng1, lat2, lng2):
    r = math.radians
    h = (math.sin(r(lat2 - lat1) / 2) ** 2 +
         math.cos(r(lat1)) * math.cos(r(lat2)) *
         math.sin(r(lng2 - lng1) / 2) ** 2)
    return 12742 * math.asin(math.sqrt(h))


def load_live(src):
    if src.startswith('http'):
        with urllib.request.urlopen(src, timeout=60) as res:
            return json.loads(res.read().decode('utf-8'))
    with open(os.path.expanduser(src), encoding='utf-8') as f:
        return json.load(f)


def num(v):
    try:
        f = float(v)
        return f if f > 0 else None
    except (TypeError, ValueError):
        return None


def looks_garbled(text):
    # Rows from a PDF with a broken font come out as Latin Extended /
    # Greek / Devanagari-digit soup. Real Indian scripts are kept.
    odd = sum(1 for ch in text if 0x100 <= ord(ch) <= 0x8ff
              or 0x966 <= ord(ch) <= 0x96f)
    return odd > 3


def clean_address(row):
    a = (row.get('address') or '').strip()
    if looks_garbled(a):
        a = ''
    a = re.sub(r'\b(City|District|State)=', '', a)
    parts = [p.strip() for p in a.split(',')]
    parts = [p for p in parts if p and p != '#']
    seen, out = set(), []
    for p in parts:
        k = p.lower()
        if k not in seen:
            seen.add(k)
            out.append(p)
    if not out:
        out = [x for x in (row.get('city'), row.get('district'),
                           row.get('state')) if x and x.strip()]
    return ', '.join(out)[:300]


def to_row(r):
    try:
        cons = json.loads(r.get('connector_types') or '[]') or []
    except ValueError:
        cons = []
    names, ports, kws = [], 0, []
    for c in cons:
        t = c.get('type')
        if t in SKIP_CONNECTORS:
            continue
        for part in str(t).split(' + '):  # e.g. "CCS2 + CHAdeMO"
            name = CONNECTORS.get(part.strip(), part.strip())
            if name not in names:
                names.append(name)
        ports += int(c.get('count') or 1)
        if num(c.get('power_kw')):
            kws.append(num(c.get('power_kw')))
    if not ports:
        ports = int(num(r.get('total_connectors')) or 0)
    kw_max = max(kws) if kws else (num(r.get('max_power_kw')) or
                                   num(r.get('charger_power_kw')))
    op = (r.get('operator') or '').strip()
    name = (r.get('station_name') or '').strip()
    if not name:
        name = f'{op} charging station' if op else 'Charging station'
    # No plug and no power listed: we only know where it is. The app shows
    # these with a "PB unverified station" tag.
    unverified = 1 if (not names and kw_max is None) else 0
    sid = 'pbin_' + r['master_station_id'].replace('PB-IN-', '')
    return [sid, round(float(r['latitude']), 6),
            round(float(r['longitude']), 6), name[:200], clean_address(r),
            names, ports, kw_max, op or None, 'pbin', unverified]


def main():
    p = argparse.ArgumentParser()
    p.add_argument('--live', required=True,
                   help='path or URL of the live stations.v1.json')
    p.add_argument('--csv', required=True, help="Eniya's CSV")
    p.add_argument('--out', default='tools/stations/out')
    a = p.parse_args()

    live = load_live(a.live)
    fields = list(live['fields'])
    ix = {f: i for i, f in enumerate(fields)}
    live_rows = live['rows']
    if 'unverified' not in ix:
        fields.append('unverified')
        live_rows = [list(r) + [0] for r in live_rows]
    if any(r[0].startswith('pbin_') for r in live_rows):
        sys.exit('The live file already has pbin_ stations. Stopping, so '
                 'they are not added twice.')

    cell = 0.002
    grid = defaultdict(list)
    for r in live_rows:
        lat, lng = r[ix['lat']], r[ix['lng']]
        grid[(int(lat / cell), int(lng / cell))].append((lat, lng))

    def near_live(lat, lng):
        ci, cj = int(lat / cell), int(lng / cell)
        for di in (-1, 0, 1):
            for dj in (-1, 0, 1):
                for la, lo in grid.get((ci + di, cj + dj), ()):
                    if km(lat, lng, la, lo) <= DUP_KM:
                        return True
        return False

    csv.field_size_limit(10 ** 9)
    added, dupes, unverified = [], 0, 0
    with open(os.path.expanduser(a.csv), encoding='utf-8-sig') as f:
        for r in csv.DictReader(f):
            lat, lng = float(r['latitude']), float(r['longitude'])
            if near_live(lat, lng):
                dupes += 1
                continue
            row = to_row(r)
            unverified += row[-1]
            # Put each value where this file's "fields" list says.
            mine = dict(zip(['id', 'lat', 'lng', 'name', 'address',
                             'connectors', 'ports', 'kwMax', 'operator',
                             'src', 'unverified'], row))
            added.append([mine.get(k) for k in fields])

    version = max(int(time.time()), int(live.get('version', 0)) + 1)
    rows = live_rows + added
    out = {
        'version': version,
        'generated': time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime()),
        'count': len(rows),
        'attribution': live.get('attribution', ''),
        'fields': fields,
        'rows': rows,
    }
    os.makedirs(a.out, exist_ok=True)
    stations_path = os.path.join(a.out, 'stations.v1.json')
    with open(stations_path, 'w', encoding='utf-8') as f:
        json.dump(out, f, ensure_ascii=False, separators=(',', ':'))
    # Same shape as the live version.json.
    with open(os.path.join(a.out, 'version.json'), 'w') as f:
        json.dump({'version': version, 'file': 'stations.v1.json',
                   'count': len(rows),
                   'bytes': os.path.getsize(stations_path)}, f,
                  separators=(',', ':'))

    print(f'live stations kept:      {len(live_rows)}')
    print(f'CSV duplicates skipped:  {dupes} (within {int(DUP_KM * 1000)} m)')
    print(f'new stations added:      {len(added)}')
    print(f'  of which unverified:   {unverified}')
    print(f'total in new file:       {len(rows)}  (version {version})')


if __name__ == '__main__':
    main()
