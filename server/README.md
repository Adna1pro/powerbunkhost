# Powerbunk server (Node.js + Express + MySQL)

The app's data, moved from Firestore to MySQL, and the API the app uses to
reach it. A phone never talks to MySQL directly: the database password would
be inside the app. **Sign-in stays on Firebase Authentication**; the server
only checks the sign-in token (no secret key needed for that).

The app still uses Firebase until it is built with `API_BASE_URL`.

| Folder | What |
| --- | --- |
| `migrations/` | The MySQL tables, with a comment on each |
| `src/tables.js` | Which Firestore field is which MySQL column |
| `src/routes/` | The API, and the same permission checks as `firestore.rules` |
| `scripts/` | Create tables, copy Firestore, import and check |
| `test/` | `npm test` (uses its own database, `powerbunk_test`) |

## 1. Run it on your Mac

Needs Node 20+ and MySQL 8.0+ (`brew install mysql && brew services start mysql`).

```
mysql -u root          # add -p if your root user has a password
  CREATE USER 'powerbunk'@'localhost' IDENTIFIED BY 'choose-a-password';
  GRANT ALL ON `powerbunk\_%`.* TO 'powerbunk'@'localhost';
  exit

cd server
npm install
cp .env.example .env   # put the password in DB_PASSWORD
npm run migrate        # creates the database and tables
npm test
npm start              # http://localhost:3000/health -> {"ok":true}
```

## 2. Copy the data (Firebase is only read)

```
export GOOGLE_APPLICATION_CREDENTIALS=~/.powerbunk-keys/admin.json
npm run export                      # data/firestore-<time>.jsonl
curl -o data/stations.v1.json https://powerbunk-7ba9e.web.app/stations.v1.json
npm run import -- --firestore data/firestore-<time>.jsonl --stations data/stations.v1.json
```

- The export walks every collection it finds, not a fixed list.
- The import then reads every row back and compares every field with the
  export. One difference = nothing is saved and it says which one.
- Every original document is also kept whole in `firestore_archive`,
  including fields and collections the app no longer uses.
- `data/` holds names and phone numbers. Git ignores it. Never commit or
  send it openly.
- To load again: add `--replace`. If the app already saved something in
  MySQL the import refuses, unless you also add `--discard-app-writes`.

## 3. Try the app on MySQL

```
flutter run --dart-define-from-file=env.json --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

To use the team's API instead of this server, build with
`--dart-define=POWERBUNK_API_BASE=https://<host>/api/v1` (add `REAL_OTP=true`:
that server only accepts a phone number checked by SMS). It wins over
`API_BASE_URL`. The code is in `lib/services/api/team_api_*.dart`; calls marked
`NOT YET` are waiting for the team's server.

`10.0.2.2` is your Mac as seen from the Android emulator. On a real phone use
the Mac's Wi-Fi address (`http://192.168.x.x:3000`). Plain http works in debug
builds only.

What differs from Firestore: lists refresh every 5 to 60 seconds and right
after your own change (Firestore pushes at once), and saving needs a
connection (Firestore queues it).

## 4. Moving to AWS

Settings, all through environment variables (see `.env.example`): `DB_HOST`,
`DB_USER`, `DB_PASSWORD`, `DB_NAME`, `DB_SSL_CA` (RDS certificate bundle),
`FIREBASE_PROJECT_ID`, `TRUST_PROXY=1` behind a load balancer, `PORT`. Then
`npm ci --omit=dev`, `npm run migrate`, `npm start`. Health check: `/health`.
The server needs https in front of it, and outgoing access to
`www.googleapis.com` (Firebase's public keys). Use utf8mb4 for the database.

Switching day, in this order:

1. Everything that writes to Firestore must be ready to switch together:
   the app, the **website** sign-up form (`/api/register`) and the **admin
   panel** (approvals, EV list). One left behind would save data where the
   others don't look.
2. Pause those writes, then export and import one last time.
3. Start the server, release the app built with `API_BASE_URL=https://…`.
4. People on an older app version still write to Firestore. Ask them to
   update, or block writes in `firestore.rules`.
5. Keep Firebase as it is until the new setup has run well for a while.
   Firebase Authentication stays in use.

`/v1/admin/chargers` lets the team approve chargers through this API. If the
central backend already does this, it can write the `chargers` table directly
instead (status, reviewed_at, review_note, rejection_reason) and delete the
row in `public_chargers` when a charger is no longer approved.
