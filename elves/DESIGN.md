# Duel: combat design

A 3D, close third-person, skill-based 1v1 duel in a medieval high fantasy setting. Controls are inspired by Smite. All characters are currently succubi: adult women with horns, small bat wings, flowing hair, armoured outfits and no tails. Blue is the player, red is the opponent.

This records the browser prototype’s rules as the target for the Godot version. Distances are in world units (1 unit ≈ 1 m in Godot). Times and speeds are in game time, and the prototype runs at 0.8× real speed (`Engine.time_scale = 0.8` in Godot).

## Controls

| Input | Action |
|---|---|
| WASD | Move |
| Mouse | Free camera and aim (no lock-on) |
| Left click (hold) | Basic attack |
| Right click | Dash in the movement direction |
| Shift (hold) | Block |
| Space | Tap to jump, hold to hover at the top of the jump |
| F | Swap blade and bow |
| Q, E, R | Abilities |
| M / Esc | Mute / pause |

## Camera
Behind the right shoulder: pivot 2 up and 0.8 right, 4.5 back, field of view 65. Crosshair in the centre.

## Health, stamina and movement
- Health 100. Stamina 100.
- Stamina regenerates at 7 per second, including while blocking, but not while jumping or flying.
- Run speed 7. Multipliers: blocking 0.4, slowed 0.5, casting 0.6, flying 1.4.
- Jump: 10 stamina, launch speed 26, gravity 135.
- Flight: 16 stamina per second. Ends on release or empty stamina.
- Dash: 25 stamina, 1.5 s cooldown, speed 28 for 0.18 s. No invincibility. Leaves wind streaks and dust.
- Dash, block, attacks and abilities all work in the air.

## Block and parry
- Block covers the front half and stops all damage.
- A blocked hit costs stamina equal to its damage. Holding the shield costs nothing.
- If stamina runs out, the guard breaks and the blocker is stunned for 1 s (that hit is still blocked).
- The shield can be raised again 0.35 s after lowering it.
- Parry: a hit landing within 0.22 s of raising the shield. Restores 25 stamina, stuns a melee attacker for 1.1 s, or reflects a projectile at 1.3× speed.

## Basic attacks
| Weapon | Damage | Interval | Reach |
|---|---|---|---|
| Blade | 11 | 0.55 s | Range 2.8, 132° arc, 0.12 s wind-up, live for 0.18 s |
| Bow | 9 | 0.7 s | Arrow speed 38, range 40, radius 0.12 |

Swapping takes 0.25 s. The AI’s blade wind-up is 0.35 s so it can be read and parried.

## Abilities
Any character can put any ability in any slot.

| Ability | Cooldown | Effect | AI wind-up |
|---|---|---|---|
| Firebolt | 5 s | 22 damage, speed 24, range 24, radius 0.35 | 0.3 s |
| Frost lance | 7 s | 14 damage, speed 34, range 30, radius 0.22, slows for 2.5 s | 0.25 s |
| Cleave | 6 s | 26 damage, range 3.8, 180° arc | 0.4 s |
| Ground slam | 9 s | 20 damage, radius 4.5, stuns 0.7 s, misses airborne targets | 0.55 s |
| Mend | 14 s | Heals 22 | 0.6 s |

- The player’s abilities cast instantly.
- Firebolt and Frost lance: hold the key to show a 3D damage path and reticle, release to fire. Block cancels.
- Shots are stopped by the ground and by cover.

## Hit feedback
- Small knockback from basic attacks (about 0.3), larger from abilities (about 1.4). None on block or parry.
- The body jolts, sparks fly, the camera shakes and the game freezes briefly. Orange is a hit, blue a block, white a parry.
- Floating text: Parry, Blocked, Reflected, Stunned, Guard broken, Knocked back, Slowed, Healed, No stamina.
- Sounds: swing, shot, hit, block, parry, dash, jump “yip”, wingbeats, abilities, victory and defeat.

## Interface
Opponent health at the top. Own health and stamina at the bottom. Ability bar with Q E R grouped apart from F and dash. Cooldowns show as a vertical sweep, with no numbers.

## Arena
Circle of radius 22, mirrored for fairness: two hills (height 2.2, radius 8), broken walls, crates, boulders and trees, ringed by rocks and trees.

## Fortress (lobby)
The player's base between battles. Click a building or its sign; Esc closes it. Four modules, each with 3 levels (100 then 250 gold):

| Module | Now | Later |
|---|---|---|
| Blacksmith | Shows weapon numbers | Forging and weapon upgrades |
| Scholar | Full-screen character setup (below) | Unlocking and improving abilities |
| Vaultkeeper | Shows gold, empty stash | Items |
| World map | Enters Duel and Training | Dungeons and other battles |

Upgrades currently change only the look. A new profile has 100 gold and each duel won gives 50. Progress is saved in `user://fortress.cfg`.

### Scholar: character setup
A 2D full screen. Done or Esc returns to the fortress. Choices save at once.

- **Character:** Wyverness, the only one so far.
- **Abilities:** Q, E and R. Any character can use any ability.
- **Weapons:** one melee (Sword) and one ranged (Bow).
- **Gear:** Helm, Armor, Pants, Gloves, Boots, two Rings and Amulet. One plain item per slot, with no stats or look yet.

## Modes and match flow
- **Duel:** “Engage!” with a horn, then the fight starts. At the end the loser kneels, the winner bows, the camera swings to the side, then a Continue button returns to the fortress.
- **Training:** three stationary scarecrows that show damage numbers and never die.

## Multiplayer
Two players, joined by a five-character share code from the World map. These rules are a first pass.

- **Co-op:** both players against two AI opponents. A fallen player stays down; the match ends when a whole side is down. Each player earns 50 gold for a win.
- **Versus:** one player against the other. No gold.
- No friendly fire: attacks and shots pass through team mates.
- You always see yourself in blue, a team mate in teal and enemies in red.
- Online there is no hit freeze and Esc does not pause.
- The host can offer a rematch.

The host's game runs the rules. A guest sends only her controls and draws what the host reports. A small relay (`scripts/net/relay.gd`) gives out codes and passes messages between the two.

```
godot --headless --path elves --script res://scripts/net/relay_main.gd -- 9080
```

Not done yet: guest movement prediction, lag compensation for parries and hits, revives, more than two players, a public relay, browser builds.

## AI opponent
Uses the bow at range and the blade up close, strafes, blocks now and then, dashes away from projectiles, sometimes flies, and picks three random abilities. With two enemies it goes for the nearest.

## Godot build order
Test and commit after each step.

1. Arena, character movement and camera
2. Jump, flight, dash and stamina
3. Blade, bow and scarecrows
4. Block and parry
5. Abilities as separate Godot resources
6. AI, match flow, sounds and effects
