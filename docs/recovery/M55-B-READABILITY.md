# KROVOVI · Recovery B · roof readability

Base: main's `41e5173abc4b210e74f6d11e2db06283629aef6d`. The M5.5 WIP is not
merged into this branch. Original procedural roof art/materials, positions,
landing rectangles, generation rebases, charge curve, timing windows, score,
progression, pricing, save formats, online ranking rules and UI are retained.

- The renderer prepares a separate bounded runway of existing roof styles ahead
  of the five-roof gameplay window. It forks generator state for presentation
  without consuming a gameplay RNG draw. A prebuilt roof becomes an actual
  landing destination using the original generator geometry without being
  recreated; far-behind presentation roofs leave only above the frame. There
  is no alpha fade to conceal a spawn. Camera and backdrop rebase together.
- The stable, uniformly scaled camera tracks the next pair starting on contact.
  It keeps the whole current/target top surface inside the viewport at charge
  time. Celebration particles and feedback remain; zoom punches no longer
  change how the buildings read. No new infill blocks or bent artwork.
- The approved painted cat frames are drawn with existing cosmetics. The three
  authored pose sets are Midnight, Ginger and Snow; the other existing cats
  use painted sprites and the same state-based motion without new costs/items.
  Rising/falling selection comes from arc progress (not viewport movement),
  and the landing/early perfect pose pivots at the authoritative paw contact.
- Reproduce: `tools/run_tests.sh`; for stress:
  `godot --headless --fixed-fps 60 res://tests/endless_integration.tscn -- --soak --narrow`.
  The run checks that the target top is in the safe area at idle, that the world
  transform is uniform, paws are at the landing point, and no scene insertion
  or retirement hits the visible viewport. State and viewport cases are pure
  tests; neither result substitutes for playing on a phone.
- Movie evidence: `tests/visual/endless_recovery_clip.tscn` is QA-only and
  drives normal Space input with calibrated holds for 24 consecutive
  simulated-player jumps, not a manual run or a WIP camera splice. Record at
  450×800 with `--write-movie <path>.avi --fixed-fps 60` from an isolated
  copy (the test writes its own user files). The Web playable build uses the
  standard launch and excludes tests.
- Stage C/M6, public builds, monetization, iOS/Android hardware QA and any
  merging remain outside this checkpoint.
