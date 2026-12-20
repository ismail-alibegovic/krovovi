# KROVOVI · E+ Tempo

Samostalna proba na osnovi verzije E. Za igru u pregledniku otvori `KROVOVI-Eplus-Tempo.html`. Za rad u Godotu 4.8 otvori `proba/project.godot` i pokreni glavnu scenu. Igra počinje u E+ na šestom nivou **Mače na kuli**.

## Razlika u odnosu na izvorni E+

Let traje 10% kraće, a ako si skok počeo pripremati još u prethodnom letu, traje 14% kraće od izvornog. Ubrzanje se ne sabira. Držanje prsta, visina i domet ostaju isti. Mačka pri spuštanju blago ubrzava, ranije poravna tijelo i mekše dočeka doskok. Promjena važi za E+ i njegovu vježbu. E ostaje nepromijenjen.

## Prvo probaj Vježbu

1. Pritisni **Vježba** pa kratko dodirni prizor. Mačka će namjerno skočiti do ivice.
2. Kad šape zasvijetle, ponovo dodirni prizor. Imaš 0,75 s. Ako promašiš, odaberi **Ponovi**.
3. Nakon spašavanja odmah dobijaš zalet. Drži dok bijela tačka ne dođe do munje pa pusti. Mačka će preskočiti jedan krov. Odaberi **E+ Zalet** za redovni pokušaj.

## Pravila igre

Svaki nivo ima četiri ribice. Na zadnji krov donesi bar tri da bi u idućoj partiji igrao kao spašeno mače. Nahranjena mačad i izbor lika ostaju dok je igra otvorena. Vježba ne otključava mačiće.

Drži prst ili lijevu tipku miša na prizoru. Pusti na tirkiznoj ribici za ulov ili na zlatnom rombu za savršen doskok. Idući skok možeš pripremiti u letu. Prerani dodir kraći od 0,16 s u letu se zanemaruje.

- **Mačji zalet** dobijaš nakon tri uzastopna savršena doskoka ako su ispred tebe još barem dva krova. Možeš čuvati jedan zalet. Kraćim skokom ga zadržavaš. Za dugi skok pusti u polju s munjom. Prerano ili prekasno puštanje može završiti padom.
- **Ribice na putu** skupljaš i zaletom. Pri uspješnom doskoku dobiješ ribicu s preskočenog krova ako je na njemu ima. Ako i na odredištu postoji ribica, ciljaj tirkiznu oznaku u polju za zalet. Dobijaš bodove za jedan doskok.
- **Spas šapama** dostupan je jednom po pokušaju u E+. Kad mačka uhvati ivicu, imaš 0,45 s za novi dodir. Ako već držiš, pusti pa odmah dodirni. Pripremljeni skok se briše. Dobiješ jedan bod i prekida se niz savršenih doskoka. Za taj skok nema ribica. Potpuni promašaj završava padom.
- **Primjer na nivou 6** je ulov na prvom krovu, savršeni doskoci na drugom, trećem i četvrtom, zalet preko petog na šesti, pa ribica na sedmom i doskok kod Mrvice na osmom.

| Tipka | Radnja |
|---|---|
| E | Uporedna verzija s ribicama |
| Z | E+ s mačjim zaletom i spašavanjem |
| V | Vježba oba poteza |
| Razmaknica | Drži pa pusti za skok ili kratko pritisni za spas |
| 1–6 ili N | Izbor nivoa ili sljedeći nivo |
| R | Ponovi, čak i tokom pada |
| G | Prikaži ili sakrij ciljeve na traci. Munja ostaje vidljiva |
| M | Isključi ili uključi zvuk |

## Izvedba

- `proba/zalet.gd` računa polje zaleta iza običnog skoka i koristi isto trajanje držanja za obične skokove kao E. Za zalet bira drugi krov i podešava visinu putanje prema visini krovova. Napredak se povećava za dva krova tek nakon doskoka. Pokušaj spašavanja koristi postojeće stanje TEETER. Dodir obrađuje isti kontroler kao za skok.
- `proba/mahala.gd` vodi ribice, mače, cilj, kameru i vidljivost krovova za oba dometa. `proba/visine.gd` određuje visine i fiziku običnih skokova. `proba/ritam.gd` prenosi pripremljeni skok na sljedeći krov. `proba/proba.gd` upravlja prikazom i odabirom verzije.
- Ovo je izdvojeni projekat za lokalnu probu. Pravila i rezultati važe unutar ove probe.

## Ponovna izrada i provjera

Uz Godot 4.8 s predloškom za Web i Python 3 pokreni `sh OBNOVI.sh` iz ovog direktorija. Ako Godot nije na putanji, postavi `GODOT_BIN` na izvršnu datoteku Godota. Skripta uvozi projekat, pokreće testove i pravi `demo.html`. Za preglednik je potrebna podrška za WebGL 2 i DecompressionStream.

Nakon uvoza projekta možeš pokrenuti samo provjeru za E+.

```sh
godot --headless --path proba --fixed-fps 60 probe_tests/sprint.tscn
```

Testovi u `probe_tests/sprint.gd` simuliraju dodire na 30, 60 i 120 sličica u sekundi. Obuhvataju šest nivoa, obje ivice, istek vremena, zadržan prst, pauzu, ponavljanje, skok pripremljen u letu, spas poslije zaleta, prelazak preko različitih krovova, ribice i završetak nivoa. Ostale scene provjeravaju rute, ranije kontrole, visine i verziju E.
