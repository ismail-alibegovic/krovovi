# Asset guide

## Architecture

The atlas groups Sarajevo, Istanbul and Paris from top to bottom. Each row contains three concepts. Alpha cutouts retain the original isometric perspective and detail. Use the complete atlas for layout, style and materials, and use cutouts to prototype facade and roof integration. Every model requires per-building placement and landing anchor calibration in Godot. The light studio shadows in the source reference do not define collision.

| City | Left | Centre | Right |
|---|---|---|---|
| Sarajevo | Mahala timber house | Ornate townhouse | Baščaršija shop |
| Istanbul | Blue timber house | Rose masonry apartments | Arched corner building |
| Paris | Haussmann apartment | Narrow slate townhouse | Limestone corner building |

## Characters

| Asset | Existing save ID |
|---|---|
| Midnight | black |
| Ginger | orange |
| Snow | white |
| Luna | calico |
| Sultan | siamese |
| Milo | tabby |
| Oreo, Smokey, Pasha | New concept variants |

The atlas poses are suitable for collection portraits and sprite integration prototypes. Animation references show the intended key poses for Midnight, Ginger and Snow. In Godot, align the paw-contact origin and the existing physics reference point before animating. Use separate layer anchors for scarves, body and shadow. Check colour contrast on each city's rooftop. Other characters can reuse the same pose timing and movement envelope while retaining individual fur patterns and silhouettes.

## UI

Use the three-panel layout in `reference/ui-concept.png`. Use warm uncoated paper and terracotta for menus, a quiet slate palette for the HUD and the existing Fraunces and Poppins fonts. Leave room around the title, use one primary button per screen and make collection states visible on the cards. Use the supplied art for the city preview. For gameplay, connect buildings with street and background layers and calibrate roof position, cat contact and target marker to the real geometry. All shown scores and balances are sample UI content. Read prices and ownership from the current catalog and save.

## Pose atlas ordering

The pose cells read left-to-right across two rows. Idle, charge, takeoff and airborne come first. Descend, land, perfect and fall follow. Individual cells retain the original atlas framing for import as separate frames. The PNGs are key-pose art, so tune offsets, easing and frame timing in Godot before judging the in-game motion. The static cutouts can retain a little studio shadow around the base. Review their alpha edges on dark backgrounds and use the project's existing gameplay shadow.

