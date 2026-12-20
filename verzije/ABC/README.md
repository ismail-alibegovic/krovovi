# KROVOVI · Proba ritma

Otvori `proba/project.godot` u Godotu 4.8 i pokreni glavnu scenu. Ova kopija radi samostalno. Za test koristi poseban prostor za spremanje pod imenom KROVOVI Proba ritma 01. Izvornu igru ostavi u njenom direktoriju.

- `proba/ritam.gd` nasljeđuje Game i sadrži pravila za A, B i C.
- `proba/proba.gd` i `proba/proba.tscn` prikazuju uporedni test.
- `proba/probe_tests` sadrži provjeru geometrije i automatsko igranje nivoa.
- `KROVOVI-Plan.md` opisuje kontrole, rezultate i ideje za naredne nivoe.

Za ponovno pravljenje jedne HTML datoteke koristi Godot 4.8 s instaliranim predloškom za Web i Python 3. Iz ovog direktorija pokreni `sh OBNOVI.sh`. Ako Godot nije na putanji, postavi `GODOT_BIN` na izvršnu datoteku Godota. Skripta provjerava lokalnu kopiju projekta i piše `demo.html` u ovaj direktorij. Za taj prikaz koristi noviji preglednik s WebGL 2. U ovoj probi prikaz i kontrole su na bosanskom jeziku.

Testovi se mogu pokrenuti i pojedinačno nakon što Godot uveze projekat.

```sh
godot --headless --path proba --fixed-fps 60 probe_tests/measure.tscn
godot --headless --path proba --fixed-fps 60 probe_tests/sequence.tscn
```

Proba je izvedena iz revizije `0c9dad0` grane `feature/journey-mode`. Uključeni su dijelovi potrebni za samostalnu igru i web izvoz. Nema potpisivanja, objave, mrežne konfiguracije ili pristupa redovnim rezultatima.
