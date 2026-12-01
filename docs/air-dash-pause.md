# Run and air-dash startups

All six fighters can air dash forward with Dash or 66 and backward with back + Dash or 44. Both directions spend the same one use per jump. Landing restores it. The timings below count stationary startup frames at 60 Hz. A dash with 8 frames of startup first moves on frame 9.

| Fighter | Forward startup, neutral → canceled | Backward startup, neutral → canceled | Forward speed × travel frames | Backward speed × travel frames | Forward / backward distance |
| --- | ---: | ---: | ---: | ---: | ---: |
| Anvil | 16 → 8 | 12 → 6 | 8 × 5 | 6 × 4 | 40 / 24 px |
| Hammer | 12 → 6 | 8 → 4 | 23 × 7 | 13 × 6 | 161 / 78 px |
| Smoke | 16 → 8 | 10 → 5 | 27.59 × 7 | 12 × 7 | 193.13 / 84 px |
| Tapper | 16 → 8 | 8 → 4 | 27.59 × 7 | 10 × 7 | 193.13 / 70 px |
| Shark | 8 → 4 | 4 → 2 | 32 × 6 | 19 × 5 | 192 / 95 px |
| Fillet | 8 → 4 | 4 → 2 | 32 × 6 | 19 × 5 | 192 / 95 px |

Every jumping P, K, S and Hs can cancel to either air dash after a hit or block. Airborne command normals use the same rule. The dash input can be buffered during hitstop, including on either hit of Tapper’s jumping S. The first unfrozen tick begins the shortened startup. A missed normal must recover before a neutral dash. Air Drives and specials follow their individual cancel rules and use full dash startup.

Canceling halves the stationary startup. Speed, travel frames, dash direction and air-use cost come from the regular dash. Listed distances cover uninterrupted dash travel in open space, before jump drift resumes. The air dash arrests incoming velocity when accepted. Hitstop freezes the dash clock, and a rollback restores the remaining startup. With the roster’s four-frame prejump, the earliest neutral air dash is on jump frame 8.

A run kicks a five-drawing dust cloud from the planted foot. Air-dash startup draws six tapered lines at the point of launch. Training’s frame timeline shows **air dash** on frames when a connected move can cancel and an air dash is available.

## Workshop tuning

Players using a locally saved move set can select **Development → Load latest workshop batch** to play the current roster.

Under **Movement & defense → Jumps & air movement**, each direction has an enable toggle, speed, travel duration and stationary startup. Forward startup accepts 1–30 frames. Backward startup accepts 0–30. Odd custom startups round up when halved. A zero-startup step retreat travels immediately and commits to its first five movement ticks. Air teleports relocate on the first tick after their startup.

The original movement reference was Leo Whitefang’s Strive air dash. The current distances and timings are tuned by fighter. [Leo movement data](https://www.dustloop.com/w/GGST/Leo_Whitefang/Frame_Data)
