# KROVOVI · G · Na osjećaj

Ova samostalna proba sadrži dva načina ciljanja na istih šest sarajevskih nivoa. Otvori `KROVOVI-Na-osjecaj.html` u pregledniku s podrškom za WebGL 2 ili u Godotu 4.8 otvori `proba/project.godot`. Igra počinje na šestom nivou, Mače na kuli, s kratkim tragom.

## Probaj isti skok s dvije vrste pomoći

- **G** prikazuje prvih 56% vremena leta u obliku bijelog traga koji postepeno blijedi. Ribica i zlatna sredina označavaju ciljeve. Trenutak puštanja procijeni sam. Trag iza mačke prati let, a potvrda savršenog doskoka ili ulova stiže kada sletiš.
- **F** prikazuje cijelu putanju i očekivano mjesto doskoka. Zlatna šapa i zvuk najavljuju savršen doskok. Tirkizna oznaka najavljuje ribicu.
- Dodirni F ili G gore desno dok si na krovu. Izbor zadržava mačku na istom mjestu, broj bodova, ribice, zalet i spas. Izbor ostaje i nakon ponavljanja nivoa u istoj sesiji. Prilikom promjene prikaza tačkasti trag se ponovo uključuje.
- Možeš i potpuno sakriti tačkice u pauzi. Za vježbu spašavanja, zaleta i savršenog doskoka pokreni **Vježbu skokova** iz pauze. Vježba koristi punu pomoć. Povratkom u igru vraćaš se na odabrani način ciljanja.

## Izazov

Za osnovni cilj stigni do mačeta s najmanje tri od četiri ribice. **Zlatnu šapu** dobijaš kad u istom pokušaju nahraniš mače i izvedeš tri savršena doskoka zaredom. Niz možeš napraviti bilo kada u pokušaju. Jedna šapa po nivou ostaje označena u pauzi dok je igra otvorena. Oba prikaza imaju ista pravila i možeš ih kombinovati.

Kratkim dodirima se približi rubu krova. Savršen skok s ruba pokupi i ribicu ako je ima na tom krovu. Tri savršena doskoka zaredom pripremaju mačji zalet ako ti preostaju bar dva krova. Povuci gore i pusti da preskočiš jedan krov i pokupiš njegovu ribicu. Zalet automatski cilja sredinu drugog krova.

Idući skok možeš pripremiti još u letu. Ako mačka uhvati ivicu, za spas treba novi dodir prije isteka kruga. Ako već držiš prst, pusti pa ponovo dodirni. Imaš jedan spas po pokušaju. Za prvi susret s ivicom u igri imaš 2,2 s, za sljedeće 1,05 s. U vježbi vrijeme za spas je neograničeno.

| Tipka | Radnja |
|---|---|
| Razmaknica | Skok ili spas |
| F i G | Puna putanja ili kratki trag |
| Strelica gore | Mačji zalet |
| P ili Esc | Pauza i izbor nivoa |
| 1–6 ili N | Odabir nivoa ili sljedeći nivo |
| V | Ulazak u vježbu ili povratak u igru |
| R | Novi pokušaj |
| T | Prikaži ili sakrij tačkasti trag |
| M | Zvuk |

## Provjera igrivosti

U dva pokušaja s istog početnog krova uporedi F i G. Posmatraj može li igrač nakon promašaja objasniti je li trebao držati kraće ili duže i zatim popraviti skok. Za narednog igrača zamijeni redoslijed. Time smanjuješ uticaj učenja rasporeda krovova na poređenje. Na ovom prototipu nema mrežne analitike.

## Izvedba

Obje postavke koriste identičan obračun dužine i putanje skoka, iste prozore za doskok i iste kontrole. U `proba/trag.gd` odabir prikaza odvojen je od izračuna skoka. `sightline()` uzorkuje početak stvarne parabole, a `wake()` već pređeni dio leta. `proba/proba.gd` prikazuje dvije vrste pomoći. Vrijednost `SIGHT` utiče samo na dužinu kratkog traga. Podešavanje ne utiče na kretanje, bodove ili otključavanje mačića. Zlatne šape i mačići se pamte dok je proba otvorena.

Za ponovnu izradu koristi Godot 4.8 s predloškom za Web i Python 3. Pokreni `sh OBNOVI.sh` u ovom direktoriju. Ako Godot nije na putanji, postavi `GODOT_BIN` na izvršnu datoteku Godota. Skripta uvozi projekat, pokreće testove i pravi `demo.html`. Preglednik treba podržavati WebGL 2 i DecompressionStream.

Za provjeru poređenja nakon uvoza projekta pokreni sljedeću naredbu.

```sh
godot --headless --path proba --fixed-fps 60 probe_tests/feeling.tscn
```

Ta provjera obuhvata šest nivoa na simuliranih 30, 60 i 120 sličica u sekundi. Testovi porede mjesto i vrijeme doskoka, bodove, ribice i zalet, provjeravaju gdje završava kratki trag, prelazak između prikaza tokom pripreme skoka i uslove za zlatnu šapu. Ostale provjere pokrivaju ranije mehanike skoka, ribice, zalet i spašavanje.
