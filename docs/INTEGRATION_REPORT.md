# Native recovery, January 2, 2027

Codex started at the verified remote 624d640, common base 3ebadb7 and Downloads 83f3d54.
Plan: retain the 68 local commits with private session trailers removed, then join the 12 tested lane commits, regenerate the street, test the camera and offer optional races. Preserve the remote recording fixtures and compact course meshes. Keep the primary roaming scene and its matching collision, light and generation pipeline together. No changes to main or Android.

Codex joined the twelve prepared lane commits. Simulator Debug builds before and after the source merge. Street regeneration is still pending.

## Checkpoint 6eb8823

The owner's private signing overrides moved into ignored Team.xcconfig. Two simulator Debug builds and unsigned device Debug passed. The local device build also passed in the developer checkout. The old historical checkout at 83463ab was an ancestor with Xcode metadata changes only. Its settings were backed up before the owner requested its removal. No private paths belong in this handoff.

The original 624d640 simulation reproduced 5,029 walks with 24 straight exits blocked, 111/125 tops mounted and 36 matching races. The new benchmark checks 18/18 bench sections, 16 headings on three rotated props, 20/30/60/90/120 Hz and variable-frame stationary jumps. At 6eb8823 the well camera still clipped on one sample. The subsequent collision guard is under test.

## First signed candidate

A three-balcony export reached 271/272 eligible tops and stranded three of 200 solo kittens. A chair impeded a railing exit and the cabinet below the rusty balcony cannot clear its side rail. Retain the source, ship without these experimental placements. Reproduce two with CAT_BALCONIES=1. A full clean generator pass from street/start produced 863,637 triangles, 172 pieces and rules byte-identical to the recovered lane. Both CC0 Poly Haven textures remain. Signed Release built. The well guard bisects a blocked camera step. Recheck the full suite.
