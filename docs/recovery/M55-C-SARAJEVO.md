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

## Sarajevo set: Baščaršija + Mahala + the city townhouse

This revision supersedes the original single-house placement above.
Two additional facade profiles adapt Ismail's first and third reference
images: an illuminated low copper shop with a kilim and a layered city
house with green plaster, limestone quoins, arched windows and flower boxes.
The approved Mahala renderer is unchanged. All facades reuse the existing
rigid wall planes, materials and roof geometry; silhouettes may differ in
the facade, but the top surfaces have not been replaced or reshaped.

Placement for review: Classic landings 2, 3 and 6; Sarajevo Endless start
(Mahala), 2 and 6. The placement function excludes other cities, ranked,
Daily, Weekly, Friend and Bonus modes. No gameplay definitions, camera or
cat code changed. A six-jump run checks all three placements and the
identity of every route roof definition (18 points on that run); the
separate gallery captures those same objects without gameplay foreground
occlusion. No production merge or publish.

## Two additional playable roof treatments: avlija and doksat

Classic and Sarajevo Endless have an avlija-inspired gate/stone wall (step
4) and a timber doksat facade (step 5). They introduce a light staggered
stone roof versus a dark slate-striped roof. In both cases the pattern is
coplanar, clipped to the existing top rectangle, and the target stays at
the original landing center. The treatment replaces only that tile's former
decorative props; generator, collision, jump input/time, camera and all
previously approved sample geometries remain unchanged. The five silhouettes
appear in the visual gallery and the six-jump test verifies the real
Classic route resource for each roof. Builds remain local previews only.
