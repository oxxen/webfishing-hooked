# Hooked

A WEBFISHING mod. If another player's bobber lands in the water close to you and they reel it in, **you get dragged back to them along the line like a fish** and plop down in front of their rod.

Jump to wriggle off the hook. It only ever moves *your own* player — everyone else sees it happen through normal position sync, so no one else needs the mod installed for it to look right.

## Behaviour

- You're "on the hook" when a caster's bobber is resting in the water right next to you.
- When they reel in (the bobber creeps back toward them), you're pulled along with it.
- A cast that lands on ground/dock near you can hook you too, briefly, during the bobber's hold.
- You slip off automatically after 30 seconds on the line.
- **Jump** at any time to wriggle free.

It plays nice with a couple of other common mods: it hands flight state back to FlyFishing untouched on release, and while you're ragdolled it drags the ragdoll body so you tumble.

## Install

### Mod manager (recommended)
Install through a WEBFISHING mod manager (r2modman / Thunderstore). It handles [GDWeave](https://github.com/NotNite/GDWeave) for you.

### Manual
1. Install [GDWeave](https://github.com/NotNite/GDWeave).
2. Copy the `wiredpink.Hooked` folder (containing `wiredpink.Hooked.pck` and `manifest.json`) into your `GDWeave/mods/` directory.
3. Launch the game.

## Notes

- This is a GDScript mod packed as a `.pck`. It does **not** patch `player.gdc` or `playerhud.gdc`.
- A debug log is written to `user://hooked.log` (capped at ~1 MB, self-rotating).

## Building from source

The mod is a single script, `wiredpink.Hooked/main.gd`. To rebuild the `.pck`, pack `main.gd` as `res://mods/wiredpink.Hooked/main.gd` with any Godot 3.5.2 PCK packer (e.g. [godotpcktool](https://github.com/hhyyrylainen/GodotPckTool)):

```
godotpcktool --pack wiredpink.Hooked.pck --action add --set-godot-version 3.5.2 mods/wiredpink.Hooked/main.gd
```

## License

MIT — see [LICENSE](LICENSE).
