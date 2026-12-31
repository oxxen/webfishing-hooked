# Hooked

A WEBFISHING mod. If another player's bobber lands on you and they reel it in, **you get dragged back to them along the line like a fish** and plop down in front of their rod.

Jump to wriggle off the hook. It only ever moves *your own* player — everyone else sees it happen through normal position sync, so no one else needs the mod installed for it to look right.

## Behaviour

- **In water:** the bobber has to rest on you (within 0.75 m, for about half a second). When they reel in, you're pulled along with it.
- **On land or a dock:** a cast that lands on you hooks you right away.
- You land just in front of the caster, so a cast from very close barely moves you.
- You slip off automatically after 30 seconds on the line.
- **Jump** at any time to wriggle free.

It plays nice with a couple of other common mods: it hands flight state back to FlyFishing untouched on release, and while you're ragdolled it drags the ragdoll body, so you flop when you land. The hook height follows your body size, including soda sizes and size mods.

## Install

### Mod manager (recommended)
Install through a WEBFISHING mod manager (r2modman / Thunderstore). It handles [GDWeave](https://github.com/NotNite/GDWeave) for you.

### Manual
1. Install [GDWeave](https://github.com/NotNite/GDWeave).
2. Copy the `wiredpink.Hooked` folder (containing `wiredpink.Hooked.pck` and `manifest.json`) into your `GDWeave/mods/` directory.
3. Launch the game.

## Notes

- This is a GDScript mod packed as a `.pck`. It does **not** patch `player.gdc` or `playerhud.gdc`.
- A debug log is written to `user://hooked.log` (wiped and restarted once it passes ~1 MB). It stays on your computer. It records nearby casts, including the usernames of the players casting.
- Coded with AI.

## Building from source

The mod is a single script, `wiredpink.Hooked/main.gd`. To rebuild the `.pck`, pack `main.gd` as `res://mods/wiredpink.Hooked/main.gd` with any Godot 3.5.2 PCK packer (e.g. [godotpcktool](https://github.com/hhyyrylainen/GodotPckTool)):

```
godotpcktool --pack wiredpink.Hooked.pck --action add --set-godot-version 3.5.2 mods/wiredpink.Hooked/main.gd
```

## License

MIT — see [LICENSE](LICENSE).
