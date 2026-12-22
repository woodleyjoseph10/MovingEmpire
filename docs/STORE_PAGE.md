# Moving Empire — Store Page Materials

Prepared Dec 17, 2026 for the public launch.

**Status: draft, not applied.**
- The live experience is still named "[NEW] Moving Empire" and has an empty description (Open Cloud, Dec 17).
- Nothing here has been entered in Creator Hub.

**Accuracy rules for everything on this page:**
- Describe only what the game does today: one starter truck, cardboard boxes, four pickup houses, one drop-off (Oak Street Home), $300 and 25 XP per job, company levels, auto-saved progress.
- **Multiplayer is not advertised.** Two-player testing (checklist section 4) has not been run. Add a multiplayer line only after 4.1–4.4 are Verified.
- **Show and call it boxes.** The only furniture item is a cardboard box. Do not show sofas, beds or other furniture in the icon or thumbnails.
- **No company expansion claims.** Progression is company XP and levels. Do not promise more trucks, employees, upgrades or new areas.
- **No phone or console claims.** Mobile and gamepad play are untested (section 7).

## Title

**Recommended: `Moving Empire`**

Drop the `[NEW]` prefix at launch:
- It is often read as clutter.
- It will be wrong in a few weeks.

If you want a launch tag, use `[NEW] Moving Empire` for the first two weeks only, then rename.

## Short description (one sentence)

> Run your own moving company: pick up jobs, load boxes into your truck, deliver them across town and level up your business.

## Game description

Roblox allows 1,000 characters; this text is about 900.

```
Start your own moving company and work your way up! 🚚📦

Take a moving job, drive your company truck to the house, carry the boxes out and load them up. Then hit the road, deliver everything to the drop-off and get paid. Every finished job earns cash and XP to level up your company.

HOW TO PLAY
1. Accept a job from the job panel.
2. Hop in your truck at the Moving Empire depot.
3. Drive to the house on your job.
4. Carry each box to your truck and load it.
5. Drive to Oak Street Home and unload.
6. Collect your pay and XP!

FEATURES
• Moving jobs at four different houses
• Drive your own moving truck
• Carry, load and deliver boxes
• Earn $300 and XP for every job
• Level up your moving company
• Your progress saves automatically

CONTROLS (PC)
W/S drive • A/D steer • F get in • Space get out • E pick up / load / unload • G put down

Ready to build your moving empire? Press Play and take your first job!
```

> **Caveat (finding F-1, Dec 17):** in the published version 8 a solo player always gets House_01. The code fix (a random free house) is committed but not yet published. Keep "Moving jobs at four different houses" only once a version with the fix is live.

## Feature list (for the store page, social posts and thumbnails)

- **Moving jobs:** accept a job, see the house and the payout, finish it for cash and XP. Abandon a job any time.
- **Box moving:** pick up boxes and furniture, carry or roll them to the back of your truck, unload them at the drop-off. (Furniture is M6: list it only once that version is published.)
- **Truck driving:** your own company truck spawns at the depot for every job. Arcade driving, plus a guide marker to your next stop.
- **Company progression:** company XP and levels, with money and level on the HUD. Progress saves between sessions.
- **Locations:** four pickup houses (Maple, Birch, Cedar, Elm) and one delivery address (Oak Street Home).
- **Not listed until verified:** multiplayer and co-op, mobile and console support.

## Icon and thumbnails

### Strongest visual selling points

1. **The blue moving truck.** It is the game's most recognisable object and reads at small sizes.
2. **Cardboard boxes in a character's arms.** They say "moving" instantly.
3. **The cash reward ($300).** A clear tycoon and job hook.
4. **The named houses and the "MOVING EMPIRE DEPOT" sign.** They give a sense of place.

### Icon (512 × 512)

**Concept: "Truck + box badge."**
- **Subject:** the blue-and-white starter truck in a 3/4 front view, filling about 70 % of the frame. One cardboard box sits on the roof or in front of the bumper.
- **Background:** a flat warm-yellow (or orange) circle or radial gradient behind it, so the blue truck pops.
- **Text:** none, or at most "ME" in a bold corner badge. Text is unreadable at icon size.
- **Avoid:** thin lines, small furniture, more than one truck (it implies features the game doesn't have).
- **Test:** shrink it to 64 × 64 and check that the truck is still obvious.

### Thumbnails (1920 × 1080; three distinct concepts)

All three are built from **real Studio screenshots** of the game (Play mode, HUD visible where noted), with bold text overlays added afterwards. Keep text to the top or bottom third and at most 4 words.

1. **"MOVE IT!" — the pickup.**
   - **Scene:** a character carrying a cardboard box across Maple House's lawn toward the open back of the blue truck. The other two boxes wait on the lawn.
   - **Camera:** low and close, with the truck and box in focus.
   - **Overlay:** "MOVE IT!" in large white text with a dark outline.
2. **"DELIVER & GET PAID" — the drive and payoff.**
   - **Scene:** the loaded truck driving down the main road past the house signs, with a motion feel (slight angle).
   - **Overlay:** a "+$300" pop-up. It matches the real payout banner; don't inflate the number.
   - **Text:** "DELIVER & GET PAID".
3. **"BUILD YOUR MOVING EMPIRE" — the company.**
   - **Scene:** the depot from above at a slight angle: the "MOVING EMPIRE DEPOT" sign and garage, **one** truck in a bay, and the money and level HUD visible.
   - **Overlay:** "BUILD YOUR MOVING EMPIRE".
   - **Avoid:** a fleet of trucks. Only one truck per player exists.

**Avoid in every image:** other players or crowds (multiplayer is unverified), furniture other than boxes, phone or console UI, and features that don't exist (hiring, upgrades, new towns).

## Discoverability

- **Genre:** Simulation.
- **Subgenre:** the closest job or tycoon option Creator Hub offers. Prefer "Tycoon" if a vehicle or job-sim option isn't available. Pick from the list shown in Creator Hub → Configure → Basic Info; the docs could not be fetched to confirm the current list.
- **Natural keywords** already in the description: *moving company, moving truck, boxes, deliver, jobs, tycoon* (add the word once only if it is natural), *level up, company, drive*.
- **Don't** add tag lists, repeated keywords, or names of other games. Roblox search penalises stuffing and players read it as spam.

## Maturity and compliance questionnaire (answers from the actual game)

Answer these in Creator Hub → the experience → **Questionnaire**. Each answer below rests on a repository and place audit (Dec 17):

| Topic | Answer | Basis |
|---|---|---|
| Violence / weapons / blood | None | No weapons, damage or health systems; truck collisions only stop the truck |
| Fear / horror | None | Daytime suburb, no scary content |
| Crude humor / strong language | None | All text is fixed UI strings |
| Romance / sexual content | None | — |
| Alcohol, drugs, tobacco | None | — |
| Gambling / paid random items | None | No random rewards; fixed $300 per job; no Robux |
| Paid items / Robux | None | No `MarketplaceService`, game passes or developer products |
| Player-made text or content | None beyond Roblox chat | No TextBox or custom text input; the company name isn't player-editable |
| Real-world social issues | None | — |
| Chat | Roblox default text chat. **Voice chat is currently enabled** in experience settings | Open Cloud: `voiceChatEnabled: true` |

- **Expected result:** Minimal / all ages. This is the questionnaire's decision, not ours.
- Open Cloud currently reports **`ageRating: AGE_RATING_13_PLUS`**. Check the questionnaire page in Creator Hub: it may be unanswered, or a previous answer may be driving it.
- Voice chat itself is limited to eligible users by Roblox. Decide whether to keep it enabled (see the checklist).
