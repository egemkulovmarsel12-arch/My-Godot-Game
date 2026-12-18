# Game Prototype Review

## 1. Game Concept

**Title:** ssssss (working title from the current Godot project settings)  
**Genre:** 3D Survival Horror / Puzzle Adventure

The player explores four streets, searches for important items, solves puzzles and unlocks gates to move forward. The goal is to complete the challenges on each street and reach the final area while avoiding monsters that can react to the player's noise.

## 2. Current Progress

### Implemented features

- [x] Four-street 3D environment with roads, houses, paths and progression gates.
- [x] Player movement and camera controls.
- [x] Flashlight with battery drain, toggle and recharge mechanics.
- [x] Inventory system for collecting, selecting, using and dropping items.
- [x] Quest HUD with objectives and progress for the four street stages.
- [x] Street 1 crystal objective: collect three crystals and place them on pedestals to open the first gate.
- [x] Street 2 switch puzzle: activate four switches in the correct order to open the second gate.
- [x] Street 3 key objective: find a lockpick, open the secure room, collect the Golden Key and unlock the next gate.
- [x] Street 4 challenges: a riddle terminal, a pressure-plate sequence, a timed sprint and four artifact slots.
- [x] Basic monster patrol, pathfinding and reactions to sounds are implemented; encounter balance still needs testing.
- [x] Horror atmosphere with fog, danger effects, heartbeat audio and procedural sound effects.
- [x] Quest progress saving and loading.

### Unfinished features and improvements

- [ ] Balance and playtest monster encounters across all four streets.
- [ ] Improve environmental details, lighting and visual polish across the streets.
- [ ] Improve player and interaction animations.
- [ ] Refine sound levels and add more environmental audio where needed.
- [ ] Playtest the complete four-street progression and adjust puzzle difficulty and pacing.

## 3. Prototype Screenshots

### Screenshot 1 — Collecting an Energy Crystal

![Gameplay screenshot showing the player collecting an energy crystal](screenshots/gameplay1.webp)

*This view shows the first street objective. The player has collected an energy crystal, and the quest HUD and inventory are visible.*

### Screenshot 2 — Close-up Gameplay View

![Close-up gameplay view in the dark first street area](screenshots/gameplay2.webp)

*This view shows another perspective of the dark game environment, with the first street objective and inventory HUD still visible.*

## 4. How One Feature Works

### Four-switch sequence puzzle

**Files:** `human.gd`, `quest_switch.gd` and `quest_manager.gd`  
**Main functions:** `Human._unhandled_input()`, `QuestSwitch.interact()` and `QuestManager.toggle_switch()`

When the player looks at an available switch and presses **E**, `Human._unhandled_input()` finds the nearby interactable object and starts the interaction. `QuestSwitch.interact()` checks that the player is on the second street stage and then sends the switch's index to `QuestManager.toggle_switch()`.

The quest manager compares the chosen switch with `SWITCHES_CORRECT_SEQUENCE`, which is currently `[2, 0, 3, 1]` (switches 3, 1, 4 and 2). A correct choice is added to the sequence, plays a sound and changes the switch's lever and indicator light to the active state. If the player chooses the wrong switch, the sequence is cleared, all four switch states are reset and an error sound plays. When all four switches are activated in the correct order, the second gate is marked as open and the quest advances to the third street.

**Predicted effect of one change:** If `SWITCHES_CORRECT_SEQUENCE` is changed to `[0, 1, 2, 3]`, the player will need to activate switches 1, 2, 3 and 4 in that order instead of 3, 1, 4 and 2. This would make the puzzle easier to remember because the order would be numerical.

## 5. Semester 2 Roadmap

| Feature | Description | Priority |
|---|---|---|
| Monster AI and Encounters | Improve monster behaviour, detection and chase balance so encounters feel more consistent and challenging. | High |
| Environment Polish | Add more visual details and improve lighting and atmosphere in the streets and houses. | Medium |
| More Puzzles and Clues | Add new puzzle variations and clearer clues that help players understand objectives. | High |
| Sound Design | Refine the audio mix and add more environmental sounds and feedback for player actions. | Medium |
| Gameplay and UI Polish | Improve animations, interaction feedback, quest information and overall game balance. | High |
