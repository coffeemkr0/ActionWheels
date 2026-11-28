# Backlog

Ideas and planned work for ActionWheels, in rough priority order. Done items move to [CHANGELOG.md](CHANGELOG.md).

| # | Item | Size | Status |
|---|---|---|---|
| 1 | Keybinds for individual buttons (slots) | Medium | Not started |
| 2 | Keybinds for individual wheels | Small | Not started |
| 3 | Show the global cooldown on buttons | Small | Done, unreleased (see CHANGELOG) |

## 1. Keybinds for individual buttons (slots)
Press a key to use one slot directly, with the wheel closed, like an action bar button.

- **How:** every slice is already a secure action button (`ActionWheelsP<wheel>S<slot>`) with the right macro, so a key can click it with `SetOverrideBindingClick(owner, true, key, buttonName)`. Binding changes are only allowed out of combat, so bindings are (re)applied when the layout is applied and when combat ends.
- **Setting the key:** the game's Key Bindings list is static, so it can't list a variable number of wheels and slots. Add a **Key** button to the editor's slot form: click it, press a key (Esc clears it), and the binding is saved with the slot, in the wheel's data.
- **Details to decide:**
  - Key-down versus key-up: slices act on the release (`useOnKeyDown = false`). A key should act on the press, or follow the game's "cast on key press" setting.
  - What a key does for a sub-wheel slot (open that wheel?) and whether a slot used by key still flashes or plays its sound.
  - Conflicts with the player's own bindings: warn when a key is already bound to something else.
  - Per-character wheels: store the key with the wheel data so it follows the right profile.
- **Risks:** binding a key the game already uses; a key stuck on a deleted or moved slot (re-resolve by wheel id and slot index when the layout is applied).

## 2. Keybinds for individual wheels
Press a key to open a specific wheel (for example one key for the Hunter wheel, another for Consumables).

- **How:** the secure openers `ActionWheelsOpen1` to `ActionWheelsOpen8` already exist. Add `<Binding name="CLICK ActionWheelsOpenN:LeftButton">` entries to `Bindings.xml` so they appear in **Esc > Key Bindings > AddOns > ActionWheels**, with names like "Open wheel 1".
- **Details to decide:**
  - The openers toggle (open, press again to close). A hold-while-pressed variant may be wanted, to match the key's hold and Auto modes.
  - Position in the list is the wheel's number, so reordering wheels changes which key opens which wheel. Show the wheel's name next to each binding if the Key Bindings screen allows (the binding labels are fixed text), or add a per-wheel **Key** button in the editor that uses the same mechanism as item 1, so the key follows the wheel and not its number.
- **Risks:** low. Same limit as the action bar macros: renumbering on reorder.
