# EV catalog in Firestore

The vehicle pickers in the app read their EV list from Firestore, so the
admin can add a car without a new app release. The list built into the app
(`lib/models/ev_catalog.dart`) is only the offline copy.

## Where it lives (database `powerbunk`)

| Path | What |
|---|---|
| `ev_models/{id}` | One document per model. `id` looks like `car-tata-nexon-ev` (type, brand, model). |
| `app_config/ev_catalog` | `{ version: <number> }`. Phones download the list again only when this changes. |

Fields of an `ev_models` document (only `type`, `brand`, `model` are required):

| Field | Type | Example |
|---|---|---|
| `type` | string | `car`, `twoWheeler`, `threeWheeler`, `commercial` |
| `brand`, `model` | string | `Tata`, `Nexon EV` |
| `plugs` | string list | `["CCS2", "Type 2"]` (spell them as in `kAllPlugs`) |
| `batteries` | number list | `[30, 45]` kWh |
| `rangeKm`, `topKmh`, `year`, `priceFrom` | number | `489` |
| `acKw`, `dcKw` | number | `7.2`, `60` |
| `body` | string | a `BodyType` name, e.g. `suv`, `scooter` |
| `aliases` | string list | other names people search for |
| `discontinued` | bool | `true` puts it lower in search |
| `order` | number | position in the picker; the seed uses 10, 20, 30… so you can slot one in between |
| `hidden` | bool | `true` removes it from the app without deleting it |

## First upload (once, by Adithiya)

1. Firebase console → Project settings → Service accounts → Generate new
   private key. Keep that file out of git.
2. Deploy the new rules: `firebase deploy --only firestore:rules`.
3. In this folder:

   ```sh
   npm install
   export GOOGLE_APPLICATION_CREDENTIALS=/path/to/key.json
   node seed.js          # dry run, writes nothing
   node seed.js --write  # uploads 1,263 models and sets the version
   ```

`ev_models.json` is made from the Dart list with
`EXPORT_EV_CATALOG=1 flutter test test/ev_catalog_test.dart`.

## Adding a car later

From the admin panel (Node/Express, with `firebase-admin`):

```js
const db = getFirestore('powerbunk');
await db.collection('ev_models').doc('car-mg-windsor-ev').set({
  type: 'car', brand: 'MG', model: 'Windsor EV',
  plugs: ['CCS2', 'Type 2'], batteries: [38], rangeKm: 332, order: 15,
});
// Always bump the version last, or phones won't notice the change.
await db.doc('app_config/ev_catalog')
  .set({ version: Math.floor(Date.now() / 1000) }, { merge: true });
```

Or by hand in the Firebase console: add the document, then change
`app_config/ev_catalog.version` to any bigger number.

The document id must be `type-brand-model` in lowercase with every run of
characters other than letters, digits and `+` turned into one `-`.
