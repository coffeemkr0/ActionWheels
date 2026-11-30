# Changelog

## Unreleased
- **Fix: the cooldown strip's ready sound could go off while you were dead.** While you are dead or a ghost (and for 4 seconds after you come back) the strip keeps tracking quietly but no longer flashes or plays a sound, because a spell finishing then is no use to you and the game's cooldown numbers can't be trusted. The log (`/aw log`) now notes when you die and revive, and when an alert was skipped for that reason.

## 1.1.3
- **Choose the ready sound's volume.** A **Sound volume** slider (20% to 100%, in steps of 20) on the Tracker tab sets how loud it is. Test it with **Test the sound**.
- **Two softer sounds:** **Soft sparkle** (a mellower, lower version of Sparkle) and **Gentle chime**.
- **Rising chime:** a bright two-note rising chime in the spirit of a "friend came online" sound.
- **The game's own sounds were removed from the choices** (ready check, raid warning, quest complete, map ping, alarm clock): the game gives addons no volume control for them, so the slider could not affect them, and the sounds made for ActionWheels are better. 11 sounds in all. If you had one of the game's sounds selected, you get the Chime.

## 1.1.2
- **Choose the "ready" sound.** The cooldown strip's sound is no longer one fixed beep: pick from 13 on the Tracker tab (8 short sounds made for ActionWheels and 5 of the game's own). Picking one plays it, and a **Test the sound** button plays it again, even in combat. It plays on the Master channel, so sound effects turned down don't silence it. Anyone who already had the sound on keeps the game's ready-check sound until they change it; new installs start on Chime.

## 1.1.1
- **Fix: the key-binding prompt was hard to read** (no background, and a stray `\n` in the text). It is now a solid box with a blue border and larger text. The same wrong file path had left the **log window** without its background and font; fixed. A test now fails if a game path is ever written that way again.
- **Icon picker:** a **Pick...** button beside the Icon box in the slot editor opens a grid of the game's icons. Page with the arrows or the mouse wheel, search by name, filter Spells / Items, hover for the name, click to choose.
- **You can drag a mount from the mount journal onto a slot.** It becomes a spell slot that summons the mount, with the journal's icon. Companion-style mounts (older clients) work too. If the game hands over something unexpected, the chat message now says exactly what it gave, so it can be fixed.
- **New icons:** a proper icon in the AddOn list (no more red question mark) and a new minimap button icon (an orange wheel of action slots with a lightning bolt), different from ReactWheel's.
- **A debug log that records by itself.** For problems that happen in the middle of combat, when typing `/aw debug` isn't possible. It keeps the last 600 lines in your saved data (so it survives `/reload` and logging out) and records state changes only: the cooldown strip's tracked list, each cooldown starting (with the numbers the game reported, and the global cooldown at that moment) and ending (and whether it was announced as ready or ignored), held or flickering cooldowns, icons changing spell, your casts, and combat starting and ending. Open it with `/aw log` (or Settings > Troubleshooting > *Open the log*), press **Select all**, then Ctrl+C to copy. `/aw log clear`, `/aw log off|on`, `/aw log print <n>` are also there. On by default.
- **Fix (in my previous cooldown-strip fix):** refreshing the strip's spell list (which happens on any settings change and after combat) forgot when each running cooldown started, so a genuine "ready" could be ignored as "too short". Running cooldowns now survive a refresh.
- **Fix: the cooldown strip sometimes announced a spell as ready that was never on cooldown.** Two causes. (1) The game can report the global cooldown a little over 1.5 seconds; that looked like a real cooldown on every spell after each cast, which then "finished" and flashed ready. The global cooldown is now recognised properly (slack for rounding, and a match against the running global cooldown), and a "cooldown" shorter than 2 seconds is never announced as ready. (2) When the tracked list changed, an icon could be handed to another spell while the old spell's cooldown was still finishing, and that finish signal made the new spell look ready; each swirl is now tied to the spell that owns it. A cooldown that vanishes for a moment while it should still have a long way to run is also held for a second before it is believed. `/aw debug` prints one line for every cooldown the strip sees finish, saying whether it was announced or ignored.
- **Fix: bandages (and other items that need a target) always landed on you.** A slot that uses such an item now uses it on your current target when that is a living friendly unit, such as your pet, the way a click from your bags does; with no friendly target it behaves as before.

## 1.1.0
New in this release: keys for single slots and whole wheels, the global cooldown on spell slots, a redesigned settings window, and a few quality-of-life changes.

- **Live wheel preview on the Look tab.** A scaled copy of your selected wheel (its icons, slot count, colours, centre hub, page arrows and a sample item count) that follows the Look sliders as you drag them. It uses the same formulas as the real wheel, so button size, ring radius, text size and centre size look right, and it shrinks to fit (and says so) when the real wheel would be bigger than the preview.
- **Look preview fixes:** the hub's name and page number were drawn underneath the hub disc and looked washed out next to the bright arrows; they now draw on top. The sample item count shows on two opposite slots (not only the top one) so the ring looks balanced. The wheel's hub contents (name, page number, arrows, back button) are also a little more vertically centred, in the preview and on the real wheel.
- **Sliders can be clicked.** Click anywhere on a slider's bar to jump to that value (snapped to the slider's step), or click and drag from anywhere on the bar. Each slider also has **-** and **+** buttons for precise single steps. Like all controls they are view-only in combat (except the window-size slider).
- **The settings window can be opened in combat.** It is view-only there: a banner in the header says so, the contents dim a little, and every change (settings, slots, wheels, keys, imports) is refused until combat ends, with one short message instead of one per click. You can still switch tabs, browse the wheel list, click slots to read them, change the window size, and use Export. The window no longer closes when combat starts, and right-click > *Edit slot...* on the wheel opens it on that slot (view-only in combat).
- **Settings window overhaul.** A bigger window (820 x 580, and a *Settings window size* slider in the Look tab) with a flat dark style replacing the default game buttons and boxes.
  - **Wheels tab is now three panes:** the list of wheels on the left (click to select; New, Copy, Delete, Move up / down, plus the selected wheel's name, *Opens first when*, on-screen button, key and *To action bar*), a big wheel preview in the middle (click a slot to edit it, drop spells, items and macros on it, change the slot count), and the slot editor on the right (type, value, label, icon, border colour, cooldown strip, Save / Clear, Swap, key).
  - **Settings, Look, Tracker and Share** are rebuilt as clean two-column pages with headed sections and consistent spacing; nothing shares a row any more.
  - **Polish pass:** buttons now have a hierarchy (Save slot and Import are filled blue; Delete, Clear slot and Restore are red; the rest are outlines); tabs are plain text with an underline; section headings are quieter uppercase labels and blue is the single accent colour (the selected slot is blue, gold is only the wheel's name in the preview); muted text is brighter; the version sits right after the title. The wheel list closes up when you have few wheels, the slot editor's hint no longer leaves a gap, options are grouped apart from the Save / Clear / Swap actions, and the preview has a faint guide disc with the selected slot's name in the middle.
  - **Button colours.** Buttons now look raised (a lighter fill than the text boxes, a bevel, a hover glow and a pressed look) and are colour-coded by what they do: blue for the main action (Save slot, Import, and the selected tab / type / wheel), green for adding (New), red for deleting and clearing (Delete, Clear slot, Restore the starter wheel, the close button), purple for key bindings (Set key, wheel Key), teal for shortcuts (To action bar, Last wheel -> action bar, Export), amber for resets (Reset position), and steel for the rest. Wheel list rows are quiet rows that turn blue when selected, and the slot count in the middle is a plain label. The tests check that the text on every button colour is readable.
  - Controls are placed by a layout helper and checked by the tests for overlaps, so a control can no longer end up under another one.
- **Keys for single slots.** Give a slot its own key (editor > slot form > **Key** button, `/aw bind <slot> <key>`) and pressing it uses that slot directly, with the wheel closed, like an action bar button. A key on a sub-wheel slot opens that wheel. Works in combat (the bindings themselves can only be changed out of combat).
- **Keys for whole wheels.** Give a wheel a key (editor > **Key** button beside *Put on action bar*, `/aw bind wheel <key>`) to open it directly. The key follows the wheel if you reorder wheels.
- Click a Key button to set it (press the key, with Shift / Ctrl / Alt if you like; Esc cancels, Backspace clears); right-click it to clear. A key has one owner: giving it to something else moves it, and a key the game already uses is mentioned (ActionWheels' binding takes priority). `/aw binds` lists them all; `/aw unbind <slot|wheel>` removes one. Keys are saved with the wheel and are not included in exports, and a copied wheel starts without keys.
- **Fix:** saving the slot form, dropping something on a slot, or `/aw set` no longer throws away the slot's border colour and cooldown-strip tick (they, and the key, are kept).
- **Global cooldown on spell slots.** Spell slices (and `#showtooltip` macros that point at a spell) now show the global cooldown as a subtle dark swipe, like the action bars, so you can see when the next spell can be cast. A spell with a cooldown of its own shows that swirl instead. Works in combat (it uses the game's cooldown duration object there). Turn it off in Look > *Show the global cooldown on spell slots* or with `/aw gcd`.

## 1.0.0
**The first release.** Radial, customizable action bars: press a key and a wheel of actions opens at your cursor; click a slice to cast a spell, use an item, run a macro, command your pet, or open another wheel. It works in combat.

- **Slots:** spells, items (found by ID, so any stack in your bags works and counts add up), macros (with `#showtooltip`), pet commands and sub-wheels. Drag spells, items and macros onto a slot, or fill them in with the editor or `/aw set`.
- **Wheels:** 4 to 12 slots, up to 8 wheels, paging with arrows, keys or the mouse wheel (which stops at the first and last wheel). Reorder, copy, rename; per-slot border colours; share wheels as text; optional separate wheels per character.
- **Live slices:** cooldown swirl (also in combat), charges and item counts, grey / blue / red for unusable / no mana / out of range, a gold highlight and the active icon for an active Aspect, tooltips, click feedback.
- **Opening it:** toggle, hold, or **Auto** (hold in combat, press-to-open out of combat) on one key; open at the cursor or screen centre; the key can open the last wheel you used. Open it with the mouse from an on-screen button (the last wheel, or one per wheel) or from an action bar macro.
- **Cooldown strip:** a small on-screen row of spell cooldowns, visible with the wheel closed, with a ready flash and sound. Pick spells by hand, or let long cooldowns appear automatically.
- **Editing:** a settings window (Wheels, Settings, Look, Tracker, Share), right-click a slice to edit or swap it, minimap button. Editing is locked in combat.
- Everything above also has `/aw` slash commands (`/aw` for the list) and is covered by an automatic test suite.

Earlier development versions are listed below.

## 0.14.7
- **Fix: an item dragged from your bags showed a question mark.** The icon was looked up by item name, which the game only resolves for items it has cached. A slot now keeps the item's ID (taken from the drag) and uses it for the icon, count, usable / range / cooldown state and tooltip. Item slots made earlier, or typed by name, get their ID looked up from your bags when the layout is applied.

## 0.14.6
- **Settings tab layout fixed.** The *Action bar buttons open* control overlapped the checkboxes on the right. The tab now has the five open-behaviour choices stacked on top, then a *More options* area below with nothing sharing a row.

## 0.14.5
- **Renaming a wheel now sticks.** The wheel name box (and the "Opens first when" condition box) only saved when you pressed Enter; clicking away lost the change. They now save as soon as you leave the box (Enter, Tab or clicking elsewhere), and Escape cancels.

## 0.14.4
- **Fix: error when clicking Delete (and Restore starter wheel) in the settings window.** Both buttons use a three-second "click again to confirm" timer that was never defined. It is now, and the test run fails if any `AW.*` function is called but not defined.

## 0.14.3
- **The key now opens the last wheel you used by default**, and remembers it across `/reload` and relogging. (It was opening the wheel selected in the editor, because that was the default; an existing profile is switched once. You can still choose *The wheel I'm editing* in Settings > *The key opens*.) An auto-open condition such as `[mounted]` still wins while it holds.
- **The mouse wheel no longer wraps around:** scrolling stops at the first and last wheel. The hub arrows and the next / previous keys still wrap.

## 0.14.2
- **The cooldown strip can be dragged from any of its icons.** Shift + drag always moves it (even when locked); a plain drag works while it is unlocked. Hovering an icon shows the spell's tooltip and a "Shift + drag" hint.

## 0.14.1
- **Tooltips on the wheel.** Hovering a slice shows the game's own tooltip for a spell or item (a `#showtooltip` macro shows the tooltip of the spell it points at). Macros list their lines, and pet commands and sub-wheel links get a short description. Turn them off in Look > *Show tooltips when hovering a slot* or with `/aw tooltips`.

## 0.14.0
- **Cooldown strip.** A small on-screen row of icons, visible with the wheel closed, showing spell cooldowns with a swirl and countdown, and a flash (optionally a sound) when a spell is ready again. Tick **On the cooldown strip** on any spell slot to always show it; spells with long cooldowns (30 seconds by default, adjustable) are added automatically while they cool down. Movable, lockable, resizable, four growth directions; Tracker tab and `/aw tracker [lock|unlock|reset]`. It is not clickable, so it works in combat (cooldowns in combat use the game's duration objects). Spells only for now.

## 0.13.2
- **Fix: spell cooldowns now show in combat.** In combat the game hides the cooldown numbers from addons, and passing them to the swirl did not work. ActionWheels now asks the game for a cooldown *duration object* and gives that to the swirl, which the game does allow. (Item cooldowns in combat still use the old way and may not show; `/aw debug` prints a "slice display problem" line if the game refuses anything.)

## 0.13.1
- **A wheel opened from an action bar button now opens at the screen centre** (the bar sits at the screen edge, so opening at the cursor pushed it off-screen). Setting: Settings > *Action bar buttons open*, or `/aw barat cursor|center`. The on-screen buttons still follow *Opens at*.

## 0.13.0
Ideas taken from ReactWheel:
- **Right-click a slice on the wheel** for *Edit slot...*, *Swap with another slot...* and *Clear slot* (out of combat).
- **Reorder and copy wheels:** editor buttons *Move <*, *Move >* and *Copy wheel*, plus `/aw wheel move up|down` and `/aw wheel copy`. Slots also swap with their neighbours (*Swap <  >*, `/aw swap a b`).
- **Border colour per slot** (None, White, Green, Red, Pink, Blue, Gold, Purple). Imported wheels keep colours.
- **Sounds:** an optional soft tick between slices and a click on use (Look tab, `/aw sounds`). Off by default.
- **Text size and centre-controls size** sliders in a new **Look** tab (which now also holds button size, ring radius and wheel scale).
- **`/aw open [first|last|<wheel>]`** opens a wheel from chat, out of combat.
- README gets a Troubleshooting table.

## 0.12.0
- **The key can open the last wheel you used** (Settings > *The key opens*, or `/aw opens last`). The default is still the wheel you are editing. An auto-open condition such as `[mounted]` still wins while it holds.
- **Mouse wheel switches wheels** while the wheel is open (scroll up = previous). Works in combat. Settings has an on/off switch and a *reverse direction* option (`/aw scroll on|off|reverse`). When switched off the mouse wheel passes through to the game again (camera zoom).

## 0.11.0
- **The on-screen button now opens the last wheel you used** (the wheel you were on when you last opened or paged), and there is a matching macro line, `/click ActionWheelsOpenLast`.
- **A movable on-screen button for each wheel** (editor > Wheels tab, or `/aw launcher wheel`). Each remembers its own position and follows its wheel if wheels are reordered.
- **Put them on an action bar:** the editor's **Put on action bar** button (and Settings > **Last wheel -> bar**, `/aw macro`) creates a small macro that clicks the right button and puts it on your cursor, ready to drop on a bar slot.
- `/aw launcher [wheel|lock|unlock|reset]`. Shift + drag moves buttons; lock applies to all of them.

## 0.10.0
- **Open the wheel with the mouse.** `/click ActionWheelsOpen` in a macro on any action bar opens the wheel (and `ActionWheelsOpen2` ... `8` open that wheel directly). An optional **on-screen button** (`/aw launcher` or Settings) does the same and can be moved with Shift + drag and locked. Both are secure click handlers, so they work in combat, and they act once per click whether the client sends a press, a release or both.

## 0.9.0
- **Auto key behaviour.** One keybind that acts as *hold to show* in combat and *press to open / press to close* out of combat. Choose it in Settings > Key behaviour, or `/aw mode auto`. The switch follows the game's combat state through a secure state driver, so it works without any addon code running in combat.

## 0.8.0
- **Square buttons.** The round discs and rings behind the slices are gone: each slice is now a square icon with a thin square border (gold while active), and the hover, pressed and click-flash overlays are square too. The editor preview matches. The centre hub stays round. Neighbouring buttons are spaced so even square corners never overlap.

## 0.7.1
- **Fix: gold highlight stuck on the wrong Aspect in combat.** If the game refused one part of a slice's display in combat (the cooldown swirl or count), the update stopped halfway and left the old highlight behind. The highlight and tint are now applied first, and the cooldown and count each fail on their own. With `/aw debug` on, such a failure prints a "slice display problem" line.

## 0.7.0
- **A spell slice stays open until the spell actually casts**, so you can keep clicking it when a cast gets blocked (auto-attack, global cooldown...). Out of combat the wheel closes once the cast is confirmed. In combat the game does not let an addon hide the wheel, so a spell slice stays open there: close it with your key or by clicking outside. Item, macro and pet slices still close on click.
- New setting **After clicking a spell**: *Close when it casts* (default), *Close right away* (the old behaviour) or *Stay open*. Also `/aw close success|click|never`.
- **Click feedback:** the slice darkens while the mouse is down, flashes white when the click registers and green when the cast is confirmed.

## 0.6.1
- **All Hunter Aspects share the active icon.** The starburst the bars show for an active Aspect is the same for every Aspect, so ActionWheels uses one icon for the whole family. It is built in (no learning step), and anything learned from your bars replaces it.

## 0.6.0
- **Active spells show their active icon, with or without an action bar.** The game swaps an Aspect's action-bar picture while it is active (your inspect output: bar icon 136116 vs the normal 136076) but no spell lookup reports it. ActionWheels now learns that icon whenever it can see it (from the bar slot, or the buff's own icon, out of combat), saves it, and shows it while the spell is active - in combat and for spells that are on no bar. The first time you have an Aspect up out of combat, it learns that Aspect.
- `/aw inspect` also shows the buff's icon and what has been learned.

## 0.5.4
- `/aw inspect <spell>` prints what the game reports about a spell: its icon from each lookup, any override, whether it is active, and (if on a bar) the bar slot's icon and checked state. A diagnostic for icon mismatches.

## 0.5.3
- **Spell slices mirror the built-in action bar.** When a spell is on one of your action bars, its slice now uses that bar slot's own icon (so it matches what the bar shows, including icon changes while an Aspect is active) and treats the bar's "checked" state as active. A spell that is not on any bar behaves as before.

## 0.5.2
- **Spell and item slices follow the live icon.** Like action-bar spell buttons, a slice re-reads its spell's icon while the wheel is open, so it changes when the game replaces or transforms the spell (override spells are resolved too). A slot with an icon you chose yourself keeps it.

## 0.5.1
- **Active slices look like the built-in action bars.** A slice whose buff is on (for example your active Aspect) now gets the game's own gold "checked" highlight over the icon and a gold frame, instead of the green ring.

## 0.5.0
- **`#showtooltip` for macro slots.** A macro slot whose text has `#showtooltip Spell` (or `/showtooltip`, or a bare `#showtooltip` meaning the first `/cast` or `/use`) now shows that spell's or item's icon, cooldown, charges, usable and range state, and the active-buff glow. Conditionals such as `#showtooltip [mod:shift] Spell A; Spell B` are evaluated live while the wheel is open. Remove the line to use a custom icon.

## 0.4.6
- **Fix: the active-Aspect highlight reverting a few seconds into combat.** Once the game starts hiding buffs, "nothing found" was being read as "buff is off". In combat a lookup can now only confirm a buff; a buff is turned off only by a removal event for one we tracked, or by you casting another Aspect. Only one Aspect can be on at a time.
- `/aw buffs` also prints the last buff changes and what caused each.

## 0.4.5
- **Fix: the active-Aspect highlight did not follow a new Aspect cast in combat.** The game hides the spell id of your casts in combat, so the cast could not be matched to a spell. ActionWheels now remembers which slice you clicked and treats the next successful cast as that spell.
- `/aw buffs` prints what each buff lookup returns for every spell slot; `/aw debug` also reports cast confirmations.

## 0.4.4
- **More accurate active-buff highlight in combat.** Asks the game's targeted player-buff lookup (`C_UnitAuras.GetPlayerAuraBySpellID`) first, which is exempt from the combat secrecy rules for your own buffs, and trusts an empty answer only when the game says the buff is readable. Buff removals are tracked through the never-secret `auraInstanceID`, and your own casts still fill in what the game hides. Outside combat nothing changes.

## 0.4.3
- **Fix: the active-Aspect highlight in combat.** The game stops reporting buffs to addons in combat, so the highlight went blank. ActionWheels now remembers which buffs were on before combat and follows your own successful casts during it (casting an Aspect turns the other Aspects off).

## 0.4.2
- **Fix: the wheel now closes after a click in combat.** The old close step ran inside a click wrapper that did not work. Each slice is now a secure macro that ends with `/click ActionWheelsClose` (a secure button that hides the wheel), and sub-wheel slices use `/click ActionWheelsGo<n>`. No more click wrapping.

## 0.4.1
- **Fix: errors in combat** ("attempt to compare ... a secret number value"). In combat the game hides cooldown numbers from addons. ActionWheels now hands them straight to the cooldown swirl without comparing them, ignores charges / usable / range when the game hides those too, and can no longer raise an error from the live display.

## 0.4.0
- **Active buffs are highlighted.** A spell slice whose buff is on you (for example your current Hunter Aspect) gets the action bar's gold "checked" highlight and frame while the wheel is open.

## 0.3.3
- The wheel now also closes from plain Lua after a click when you are out of combat (the secure close step did not work in testing). In combat it still relies on the secure step; `/aw debug` now shows whether that step ran.

## 0.3.2
- **Fix: the wheel now closes after a slice is clicked.** The close step read the click's press/release state in a place where it isn't available, so it never ran.

## 0.3.1
- **Fix: clicking a slice did nothing and left the wheel open.** Slices only listened for the mouse release, and newer clients ignore that when "cast on key press" is on. They now listen for both and act on the release, so the setting doesn't matter.
- `/aw debug` prints what a slice received when you click it.

## 0.3.0 (milestones 3 and 4)
- **Editor window** (`/aw` or the minimap button): a preview ring you can drop onto, a slot form (type, value, label, icon), wheel picker with New / Delete / rename / slot count. Locked in combat.
- **Drag and drop** spells, items, macros and pet bar buttons onto a slot, in the editor or on the open wheel.
- **Settings tab:** key behaviour, open position, button size, radius, scale, minimap button, key bindings button, restore the starter wheel.
- **Share tab:** export / import wheels as text. Imports are strictly validated and macros are shown for confirmation.
- **Separate wheels per character** (optional).
- **Auto-open wheel:** a macro condition (for example `[mounted]`, `[stance:1]`, `[combat]`) decides which wheel opens first, switched by a secure state driver so it works in combat.
- **Minimap button**: left-click for the editor, right-click to pick a wheel to edit.
- First-run hint to bind a key.

## 0.2.0 (milestone 2)
- **Live slice state:** cooldown swirl (the global cooldown is ignored), spell charges and item counts, grey-out when unusable, blue when out of mana, red when the target is out of range. Works in combat.
- **Multiple wheels and sub-wheels:** `/aw wheel new|select|rename|delete`, up to 8 wheels. A slot can open another wheel (`/aw set 8 wheel Extra`) and the sub-wheel gets a **back** button.
- **Paging:** hub arrows, plus key bindings for **Next wheel** and **Previous wheel** while the wheel is open. The wheel you are editing always opens first.
- All of the above switches pages through secure code, so it works in combat.

## 0.1.0 (first milestone)
- Secure radial wheel that opens, closes and acts in combat.
- Slice types: spell, item, macro and pet command.
- Open by toggle or hold, at the cursor or screen centre.
- `/aw` slash commands to fill slots until the drag-and-drop editor arrives.
