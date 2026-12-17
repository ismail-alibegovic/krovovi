# KROVOVI M5.5 — Redesign in Godot

Work in the existing Godot repository `ismail-alibegovic/krovovi` using this package as the art direction. Read the repo instructions, confirm the current Godot version, check the working tree, and branch from the latest `main`. Leave unrelated work intact. Create a review PR after visual and functional QA. The owner tested the existing game and likes the jump feel. Preserve its charge curve, controls, jump timing, scoring, course seeds, collision geometry and ranked replay parity.

## Start with one playable slice

Build Sarajevo + Midnight + the new Home screen first. Use the same implementation paths and scenes that will ship. Capture original and updated gameplay at the same seed, jump index and viewport. Once that slice is coherent, extend the recipe to Istanbul and Paris, the existing unlocked cats and the collection. Review the actual gameplay at a small portrait resolution throughout.

## Art assets and gameplay geometry

Read `ASSET-GUIDE.md` and open the PNGs in `reference/`. Work from the supplied cutouts. They have a painted lighting pass and need visual calibration in-engine. Use different silhouettes and facade compositions in each city. Sarajevo mixes terracotta mahalas and ornate stucco, Istanbul timber bays and terraces, Paris slate mansards, dormers and ironwork. Each city needs at least three distinct playable visual families. Use city-specific silhouettes for distant buildings too.

Keep art selection cosmetic and deterministic. Use a stable visual seed independent of the course RNG. Keep the current RooftopDef and RooftopGeometry authorities for gameplay. Match all four landing-polygon corners to the rendered flat surface using calibrated local anchors. Where a full PNG cannot fit, split roof and facade artwork and fit the art to the existing roof projection. Use the reference architectural details in those layers. Keep parapets, flowers and chimneys out of the landing zone and away from cat/target silhouettes. Confirm the cat can land where the art says it can.

Reframe camera and layers so the city extends into the empty lower portion. Anchor buildings visually to streets and surrounding blocks, and preserve comfortable negative space in the sky. Use foreground occlusion selectively and maintain clear current and next roof edges. Keep changes in the visual camera/rendering path. Validate zoom, safe areas and target visibility in tall and short portrait layouts.

## Characters and collection

Use the supplied nine character cutouts as design references and collection portraits. Map existing six cat IDs before considering new unlocks. Keep stored IDs, prices, coins, owned items, equipped items and existing save compatibility. Map animation to existing cat states and use one common origin, paw baseline, collision shape, visual scale convention and scarf attachment scheme. Fit the reference poses to the character before extending to other coats. Prioritize idle, charge, takeoff, air and landing, then existing perfect, fall and celebration states. Ensure the crouch remains a readable measure of charge. Verify paws, shadow and scarf remain stable across poses and that the sprite is readable at gameplay size.

Build a fullscreen collection with a readable balance and category navigation for Cats, Worlds and Scarves. Each cat has a visible preview and a clear Locked, Owned or Equipped state. Preview selection is independent of ownership and equipped state. Unlock spends coins once via existing collection logic. Show price and insufficient balance clearly, provide a confirmation, and let the player equip after unlock. Restore the selected items after restart. Preserve the existing offline economy. Keep actual commerce, ads and telemetry disabled.

## Screens

Use the manually laid out reference in `reference/ui-concept.png` for composition. Match the matte cream and terracotta menus, dark compact HUD, Fraunces headings, Poppins controls and simple matte surfaces. Home has a refined KROVOVI wordmark, selected cat in the selected city, primary Play, mode selector, coin balance and compact settings entry. Keep access to Classic, Bonus, Endless and Challenges states. Start Play without an unnecessary extra confirmation. Keep settings out of the main composition. Match Pause and results to the same matte visual style and keep retry immediately available. Preserve EN/BS localization, long-label behavior, keyboard/touch input and safe areas.

## Verification and handoff

- Start with a fresh Godot import and run `tools/run_tests.sh`. Check whether the repository already has CI and add a fresh-checkout import/test job where absent.
- Rebuild the standard Web export. Revalidate Playwright click targets after the menu redesign and run the web suite when browser dependencies are available.
- Re-run ranked parity and test that the same seed and inputs produce identical scores and landed roofs. Verify Classic, Endless, Daily and Weekly, instant retry and save/collection compatibility.
- Test unlock at exact balance, insufficient balance, repeat confirmation, equip and force quit/relaunch. Verify settings and locale persistence.
- Capture matched before/after shots for menu, gameplay in all three cities, collection, locked cat detail, pause and results. Include screenshots with the landing geometry overlay for internal review.
- Prepare local playable web output and Android APK / iPhone Xcode export when toolchains are available. Report actual test results, measured sizes and observed performance. Distinguish Chromium emulation, native builds and physical-device tests. Keep the PR open for review.
