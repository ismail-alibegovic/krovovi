# Recovery C | One Sarajevo mahala house

The reference is the timber-and-plaster layering of traditional Sarajevo
domestic architecture, including the upper sections of [Svrzo's House](https://www.muzejsarajeva.ba/en/2026/01/09/despica-kuca-sutra-otvara-vrata-uz-besplatan-ulaz-2-2-2/).
This is a stylized house, not a reconstruction of the museum. The approved
roof terrace remains intentionally walkable. No bitmap is stretched onto it.

- One art treatment: rendered on Classic's third landing roof, or the
  Sarajevo Endless starting roof. No other house is substituted in that
  run; other cities, ranked, Daily and Weekly are untouched.
- The facade is drawn in two fixed wall-local planes with timber boarding,
  warm lit divided windows, plaster and a low stone base. The exact roof
  def, top mesh, center, rim, camera framing, landing surface and new cat
  animation are unchanged from B.
- `tests/visual/sarajevo_mahala_clip.tscn` makes three uninterrupted Classic
  jumps through the game's input path. It checks the target is backed by
  the unchanged geometry resource, then records the actual landing.
- Run `tools/run_tests.sh` in a disposable checkout or use a separate user
  profile. The C Web export is a private review package. Merging, architectural
  rollout, public publishing, ads, billing and M6 are outside this checkpoint.

## Mahala reference pass

Refined this one facade against Ismail's second image (Mahala): clay eaves,
slight visual oriel offset, timber supports, painted arched entry and lamp,
stone base, planters and vine. The wall graphics stay on fixed projection
planes; the roof category, bounds, city selection and B gameplay code are
byte-for-byte unchanged. It is a design adaptation, not the supplied image
wrapped over the original geometry.
