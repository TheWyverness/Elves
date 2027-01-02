# Duel: combat design

A 3D, close third-person, skill-based 1v1 duel in a medieval high fantasy setting. Controls are inspired by Smite. The heroes are adults with horns, bat wings, armoured outfits and no tails: Wyverness, a succubus, and Elsavier, an incubus. Blue is the player, red is the opponent.

This records the browser prototype’s rules as the target for the Godot version. Distances are in world units (1 unit ≈ 1 m in Godot). Times and speeds are in game time, and the prototype runs at 0.8× real speed (`Engine.time_scale = 0.8` in Godot).

## Design pillars
- **Skill decides fights.** Aim, timing, movement and reading the opponent matter more than gear.
- **No XP grinding and no character levels.** (Fortress buildings have none either.)
- **No attribute stats.** There is lots of gear to come, and its bonuses change gameplay stats directly.

## Controls

| Input | Action |
|---|---|
| WASD | Move |
| Mouse | Free camera and aim (no lock-on) |
| Left click (hold) | Basic attack |
| Right click | Dash in the movement direction. Elves: keep holding for stealth |
| Shift (hold) | Block |
| Space | Tap to jump, hold to hover at the top of the jump |
| F | Swap blade and ranged weapon (a blade sliding from its sheath means blade, an arrow being nocked means bow or prism) |
| Q, E, R | Abilities |
| C | Use a Healing Charge |
| B | Channel a Fortress Portal (exploration only) |
| M / Esc | Mute / pause |

## Camera
Behind the right shoulder: pivot 2 up and 0.8 right, 3.2 back, field of view 65. Crosshair in the centre.

The camera is leashed, so WASD visibly moves the character: she can move 1.0 from the camera's anchor before it follows (only 0.4 to the right, to keep her off the crosshair). The mouse turns the view around her, more slowly left and right than up and down. Height is followed at once. Numbers in `scripts/camera_rig.gd`.

## Hero stats
Every hero has these gameplay stats. Each can be improved on its own, by gear or by spending Crystals. Rank 1 costs 50 Crystals and each later rank 1.2× the one before (50, 60, 72, 86, 104…), rounded to a whole Crystal. HP, stamina, stamina regeneration, attack damage and critical damage go to rank 999. The others stop where more would break the game (limits below), which gear counts towards too. Gear bonuses add on top of ranks. The numbers live in `scripts/stats.gd`; loot in `scripts/fortress/loot.gd`.

| Stat | Base | Per rank |
|---|---|---|
| HP total | 100 | +8 |
| Healing Charges | 2 | +0.15, whole charges only, rounded down (max 5) |
| Stamina total | 100 | +8 |
| Stamina regeneration rate | 7 /s | +0.5 |
| Dash distance | 5.04 | +0.25 (max 12) |
| Dash cooldown | 2.2 s | −0.08 (min 0.5 s) |
| Basic attack damage | 100% (blade 11, bow or prism 9) | +4% |
| Basic attack cooldown | 100% (blade 0.8 s, bow or prism 1.0 s) | −3% (min 60%) |
| Block charges | 4 | +0.25, whole charges only, rounded down (max 20) |
| Parry window | 0.15 s | +0.01 (max 0.4 s) |
| Movement speed | 7 | +0.2 (max 14) |
| Flight speed | 9.8 | +0.3 (max 20) |
| Flight stamina cost | 16 /s | −1 (min 4 /s) |
| Critical hit chance | 5% | +3% (max 100%) |
| Critical hit damage | 150% | +10% |

The stats are shown, and ranks bought, on the Scholar's character screen. The AI uses base stats.

- **Critical hits** apply to basic attacks only, blade, bow and prism. Abilities never crit. Blocked and parried hits never crit. A crit shows in red with "!".
- **There is no health regeneration and there are no healing abilities.** The only healing is the Healing Charge. (Resurrection brings back fallen minions; it heals no one still standing.)
- **Healing Charges:** pressing C spends one and restores 25% of max HP at once. A spent charge is gone for the rest of the battle, waves and exploration levels included. Only a Healing Rune gives one back. None is spent at full health. Minions have none. A computer hero uses one at half health or less, at least 6 s apart.

## Heroes
The table above is Wyverness. Elsavier is tougher and less agile. Each hero has their own bought ranks and worn gear, added on top of that hero's base. Crystals, the stash and ingots are shared.

| Base stat | Wyverness | Elsavier |
|---|---|---|
| HP | 100 | 135 |
| Attack damage | 100% | 115% |
| Block charges | 4 | 6 |
| Stamina | 100 | 80 |
| Stamina regeneration | 7 /s | 6 /s |
| Dash distance | 5.04 | 4.2 |
| Dash cooldown | 2.2 s | 2.6 s |
| Movement speed | 7 | 6.4 |
| Flight speed | 9.8 | 8.4 |
| Flight stamina cost | 16 /s | 20 /s |

His body is also a little bigger (radius ×1.12, height ×1.05), so he is easier to hit. A computer hero is either one, at random.

### Elven Huntress
The archer of the Elven Isles, both as an enemy hero and as their bow minion. The player cannot choose her, and places elsewhere never pick her at random. In `scripts/world/locations.gd`, `"hero": "huntress"` makes her a place's hero and `"huntress": 3` adds three minions. Every place on the Elven Isles has her as its hero, with huntress minions and no other enemies.

- **Hero:** base stats as in the table above. Bow and blade, and random abilities, like any computer hero.
- **Minion:** a succubus's numbers and behaviour, with the bow in place of the prism.
- **Look:** `assets/characters/huntress.glb`, about 14,000 triangles, with a 1024 texture. Her cloth and corset take the team or tier colour (`huntress_dye.png`). She has no wings. She cannot fly; she has stealth instead (see Stealth).
- Her bow is part of the model. Each basic shot raises it, draws and looses, over whatever her body is doing. The arrow still leaves at once.

## Stamina and movement
- Stamina is spent on jumping, flying and dashing. It regenerates at the regeneration rate, but not while jumping or flying.
- Movement multipliers: blocking 0.4, slowed 0.5, casting 0.6. They apply to both running and flying.
- Jump: 10 stamina, launch speed 26, gravity 135.
- Flight: uses the flight speed and stamina cost. Ends on release or empty stamina.
- Dash: 25 stamina, lasts 0.26 s, covers the dash distance, then cools down. No invincibility. Leaves wind streaks and dust.
- A dash stops on contact with any character, friend or foe. The momentum window after it starts from the stop.
- The dash hitbox is wider against enemies: it also catches one up to 0.6 to either side of body contact, and the dasher stops level with them.
- Dashing into an enemy does 6 damage with no knockback. It can be blocked or parried (a parry stuns the dasher). It never crits or gets the combo bonus.
- A dash that lands unblocked slows the target for 0.6 s, and for that time running at her stops against her body instead of sliding round it.
- Dash, block, attacks and abilities all work in the air.

## Stealth (Elves)
Elves cannot fly, so they have stealth instead. It applies to every Elven Huntress: player, computer hero and minion.

- Hold the dash button: the dash happens as usual, and if the button is still held when it ends, she enters stealth. Tapping only dashes. A dash that cannot be made (cooldown, no stamina) gives no stealth.
- Stealth drains stamina at the **flight cost** (16 /s, lowered by the same ranks and gear). Stamina does not regenerate meanwhile. Movement speed is unchanged.
- It ends only when the button is released or stamina runs out. Attacking, casting, blocking, being hit and stuns do not end it. After running out, she must dash again.
- **Every attack made from stealth gets the momentum combo bonus.**
- Enemies see nothing of her: no body, shield or wind-up orb. Her own side sees her shaded.
- She can still be hit by anything that reaches her, and hits show their sparks and damage numbers. Arrows, spells and ability effects stay visible.
- Nothing seeks her: computer fighters, Magic missile and Chain lightning cannot target her, previews do not light up on her, and camps and ambushes do not notice her (a wounded enemy still wakes its camp).
- A computer Elf that loses her target goes to where it was last seen. Computer Elf heroes, and Rare or higher Elf minions (those that can dash), use stealth: half the time when they dash with stamina to spare, holding it 1.5–3.5 s. Heroes also slip away now and then unprompted. Numbers in `scripts/ai_fighter.gd`.

## Block and parry
- Block covers the front half and stops all damage. It does not use stamina.
- Each blocked hit costs 1 block charge, whatever its damage. Holding the shield costs nothing.
- Charges come back one every 4 s, up to the hero's maximum.
- Spending the last charge breaks the guard and stuns the blocker for 1 s (that hit is still blocked). The shield cannot be raised with no charges.
- The shield can be raised again 0.35 s after lowering it.
- Parry: a hit landing within the parry window after raising the shield. Costs no charge, stuns a melee attacker for 0.7 s, or reflects a projectile at 1.3× speed.

## Affinities
Every basic attack and ability has exactly one affinity. **Any new one must be given an affinity**, both here and in the game (an ability's `affinity` in its `.tres`, with a `description` for its hover text; basic attacks in `scripts/weapons.gd`). It groups the abilities on the Scholar's Abilities tab and is not shown on the battle HUD. So far it changes no damage.

| Affinity | For |
|---|---|
| Melee | Blade and body blows |
| Archery | Arrows |
| Arcane | Non-elemental magic |
| Fire, Ice, Electric | Elemental magic |
| Focus | Buffs, auras and other support |

## Basic attacks
| Weapon | Affinity | Base damage | Base cooldown | Reach |
|---|---|---|---|---|
| Blade | Melee | 11 | 0.8 s | Range 2.8, 132° arc, 0.2 s wind-up, live for 0.22 s, hits one enemy |
| Bow | Archery | 9 | 1.0 s | Arrow speed 30, range 40, radius 0.12 |
| Prism | Arcane | 9 | 1.0 s | Magic shard speed 30, range 40, radius 0.12 |

The **Prism** is the magical ranged weapon. Its shard follows every arrow rule (crits, momentum, block, parry and reflect, cover, sticking where it lands, how a beaten minion falls) and differs only in looks and sound. The Prism is a sphere of red magic circled by rune hoops and crystal splinters, and its shot is a smaller one with a wake. They are red, so that they are not read as a rarity colour. A hero uses it by equipping a Prism in the Ranged slot; with that slot empty she or he has the basic Bow.

A blade swing hits only the first enemy it meets (the closest in the arc), even if blocked or parried.

Swapping takes 0.25 s. The AI’s blade wind-up is 0.45 s so it can be read and parried.

## Momentum combo
Any damaging basic attack or ability, spells included, deals **+20% damage** when delivered with momentum, and shows "Combo".
- **After a dash:** during the dash and for 0.35 s after it.
- **Falling:** while descending from a jump or flight, and for 0.1 s after landing. Hovering does not count, nor does running off a slope.
- **Stealth (Elves):** any attack made while in it.
- Arrows, prism shards and spells are judged when fired. A blade swing counts if there is momentum when it starts or when it lands.
- Stacks with critical hits. Blocked and parried hits get nothing, and a reflected shot loses the bonus.
- Applies to heroes, the AI and scarecrows alike.

## Abilities
Any character can put any ability in any slot.

| Ability | Affinity | Cooldown | Effect | AI wind-up |
|---|---|---|---|---|
| Firebolt | Fire | 5 s | 22 damage, speed 24, range 24, radius 0.35 | 0.3 s |
| Frost lance | Ice | 7 s | 14 damage, speed 34, range 30, radius 0.22, slows for 2.5 s | 0.25 s |
| Cleave | Melee | 6 s | 26 damage split evenly among the enemies hit, range 3.8, 180° arc | 0.4 s |
| Ground slam | Melee | 9 s | 20 damage, radius 4.5, stuns 0.7 s, misses airborne targets | 0.55 s |
| Arrow rain | Archery | 10 s | 3 volleys of 8 on a circle of radius 3.5, up to 18 away, after 0.6 s | 0.45 s |
| Inferno | Fire | 10 s | 60° cone, range 5, 3 burns of 8 over 1 s; follows the aim | 0.45 s |
| Shield bash | Melee | 9 s | 12 damage, range 2.4, 100° arc, stuns 0.9 s, large knockback | 0.3 s |
| Chain lightning | Electric | 8 s | 18 damage, range 13, 40° aim cone, leaps up to 6 to 3 more (×0.7 each) | 0.35 s |
| Resurrection | Focus | 60 s | Raises every fallen allied minion in a circle of radius 5, up to 18 away, at full health | Not used by the AI |
| Multi shot | Archery | 7 s | 5 arrows of 7 in a 30° fan, speed 30, range 25; several can hit one target up close | 0.35 s |
| Fireball | Fire | 9 s | 22 damage, speed 18, range 26; bursts on impact or at full range, 22 to others within 3.5; cover shields | 0.45 s |
| Blizzard | Ice | 14 s | 4 volleys of 6 on a circle of radius 4, up to 18 away, after 0.7 s; each slows for 1 s | 0.5 s |
| Magic missile | Arcane | 7 s | 16 damage, speed 16, homes on the nearest enemy hero, else the nearest minion; turns 3 rad/s | 0.35 s |
| Lightning | Electric | 12 s | 24 damage, instant beam 22 long and 2.6 wide, passes through everyone; stopped by cover and ground | 0.65 s |
| War cry | Focus | 18 s | Caster and allies within 8 deal +25% damage for 6 s; does not stack | 0.3 s |
| Ember aura | Focus | 16 s | Follows the caster: 6 burns of 5, one a second, radius 3.5 | 0.4 s |

- Each Multi shot arrow, Blizzard volley and Ember aura burn is also a separate hit. Parrying Blizzard, Lightning, Ember aura or a Fireball’s splash does not stun the caster. A parried Fireball (direct hit) or Magic missile flies back, and the missile homes on its caster.
- Lightning shows a path while held, and Multi shot and Blizzard their area. Magic missile, War cry and Ember aura cast on the press. A computer fighter fixes Lightning’s aim when its wind-up starts, so step aside.
- Neither a stun nor the shield puts Ember aura out. War cry’s boost covers all damage, basic attacks included; a minion’s War cry is weaker, like its other abilities.
- Each Arrow rain volley and Inferno burn is a separate hit, so each one blocked costs a charge.
- Parrying Arrow rain, Inferno or Chain lightning stops that hit but does not stun the caster.
- Raising the shield or being stunned puts Inferno out. A block or parry ends a lightning chain.

- The player’s abilities cast instantly.
- Firebolt and Frost lance: hold the key to show a 3D damage path and reticle, release to fire. Block cancels.
- Resurrection: hold the key to show the circle, release to use. With no fallen minion of yours inside, nothing is cast and no cooldown starts.
- Cleave, Ground slam, Arrow rain, Inferno, Shield bash and Chain lightning: hold the key to show the area of effect, release to use. Block cancels.
- Looks: reticles are see-through rune circles, fans and winding ribbons in the ability's colour, each with its own emblem, bright on a target and dimmed behind fighters. The raised shield is a blue magical ward: a domed spell circle of turning runes, sigil and rings. It looks the same during the parry window. Art and credits are in `assets/vfx` (emblems are CC BY 3.0).
- Cleave’s share is worked out before it lands: a blocker still takes up a share.
- Shots are stopped by the ground and by cover.
- Arrows, Arrow rain’s included, have a steel broadhead, a thin wooden shaft and three barred feather vanes, and leave a modest green trail.

Wyverness and succubus minions use her own model (`assets/characters/wyverness.glb`); Elsavier and incubi use his (`assets/characters/incubus.glb`). On both, the armour and wings (and his cloth and gems) take the team or tier colour; skin, hair and horns stay as painted, as does the metal trim on her armour. The dyed areas are marked in `assets/characters/wyverness_dye.png` and `incubus_dye.png`. Neither has a sword model: blade attacks are slashes (claws, for her), with the same numbers, sword slot, bonuses, sound and sweep.

All characters' legs walk, run and backpedal with their movement, and tuck in the air. A dash uses the jump animation, on the ground or off it. In flight the body ducks (leaning forward, knees drawn up) while the wings beat, and attacks and flinches in the air stay ducked. It is only a look: the hit box does not change.

## Hit feedback
- Small knockback from basic attacks (blade 0.55, arrows and shards 0.3), larger from abilities (about 1.4). None on block or parry.
- The body recoils away from the blow and flashes white. At the point of contact there is a burst of sparks and light, and for melee a cut streak. Orange is a hit, blue a block, white a parry.
- Hits that the player gives or takes shake the camera, zoom it in for an instant and freeze the game briefly (longer for melee, heavy hits and parries). Minions in the battle do not turn this off. Online there is no freeze. Other fighters' hits only shake it a little.
- A heavy hit (critical, combo, Cleave, Ground slam, Shield bash or a killing blow) recoils further and adds a low boom.
- A blade swing has a white crescent that sweeps with it. Its swoosh starts just before the blade is live; a long (AI) wind-up also gets a quiet warning sound.
- Floating text: Parry, Blocked, Reflected, Stunned, Guard broken, Knocked back, Slowed, Healed, Healing Charge restored, No healing charges, Full health, No stamina, Combo.
- Sounds: weapon swap (your own only), swing (and wind-up), shot, slash (melee hit), hit (ranged or spell), heavy hit, block, parry, dash, jump voice (each hero has their own), wingbeats, abilities, battle start (a clash of swords, also at each new defense wave), ambush and enemies sighted. Winning and losing have no sound. They are in `assets/sounds` (recordings, with synthesised layers on the fighting sounds; the slash is a clash of metal on metal; CC0, `assets/sounds/CREDITS.txt`), most with several takes so repeats vary.

## Interface
Opponent health at the top. Own health, stamina and block charge pips at the bottom. Ability bar with Q E R grouped apart from F, dash and the Healing Charge count. Cooldowns show as a vertical sweep, with no numbers, and a slot flashes as it comes ready.

The HUD is blackened iron and old gold, lettered in Cinzel (`assets/fonts`, OFL). Ability slots carry the same emblems as their reticles. Block charges are small shields, lost health drains away from a bar a moment after the hit, and the screen edges throb red below 30% health. Drawn in `scripts/hud.gd`.

## Battle types
Each place on the world map has one (`scripts/world/locations.gd`). Duel, Co-op and Versus are always arena fights.

| Type | Fight | Places |
|---|---|---|
| Arena | Every enemy is there from the start, in a mirrored arena | Duelling ground, Sulphur gate, Obsidian keep, the four passes, Ashfall crossing, Bone bridge, Widow's spire, Coral reach, Moonlit lagoon, Ilsaria |
| Defense | The same arena; enemies arrive in waves | Cinder hollow (3 waves), Scorched shrine (3), Sunken crypt (4), Blood altar (4), Pearlshallow (3), Tidecaller shrine (4) |
| Exploration | Open country; enemies camp, patrol and lie in ambush | Broken watchtower (3 camps, 1 patrol, 1 ambush), Sulphur pits (3, 1, 1), Wyrm's maw (3, 1, 2), Ember mine (5, 2, 2), Palmwatch (3, 1, 1), Sunspire grove (3, 1, 1) |

The Elven Isles use the Meadow biome until they have a tropical one of their own. Every battle on Demon Mountain is under the open Brimstone sky, in the lava cavern or in the dungeon.

## World map
Two levels, over a map 3600 × 2400 map units. The **world map** shows only the five realms, their borders and names; click one for its **regional map**, with its places, roads and terrain. Drag to move a region; the wheel, trackpad or + and − zoom, from the whole region to 1.6×. **World map** or Esc goes back.

For speed, a region’s terrain (`world_map_art.gd`, `world_map.gdshader`) is painted into a texture once per game session, never every frame. While the map is open the 3D courtyard is not drawn and the game runs at 30 frames a second. Borders are in `world_map_screen.gd`; places, roads and sea routes in `locations.gd`.

| Realm | Where | Land | Capital | Now |
|---|---|---|---|---|
| Demon Mountain (the player's) | Centre | Brimstone | Demon Fortress | Playable: incubi and succubi |
| Kingdom of Aldermere (humans) | East | Woodland | Highcrown | Shown, locked |
| The Elven Isles | West | Tropical | Ilsaria | Playable: Elven Huntresses |
| Coalition of Mages | North | Winter | The Concord Spire | Shown, locked |
| Barbarian Wildlands | South | Desert | Skull throne | Shown, locked |

A locked place can be opened to read about it, but not fought over.

### Defense
- The next wave comes 4 s after the last enemy of this one falls, through gates on the edge at least 16 from the player.
- Health carries over. Nothing heals in the break: Healing Charges cannot be used until the next wave, and do not refill.
- Win by beating the last wave. Numbers in `scripts/battle/defense.gd`.

### Exploration
- Asymmetric country of radius 70 outdoors, 60 indoors: rolling ground, clumps of cover and a campfire at each camp (`scripts/campfire.gd`), hidden by haze until you are near (`scripts/wilds.gd`).
- Enemies amble at their camp until the player is within 18 and in view, within 6, or damages one of them. The whole camp wakes together and then gives chase.
- **Patrols** walk a triangular loop, clear of cover, at 1.8 a second. They notice the player as camps do, then give chase.
- **Ambushes** lie on the way from the start to a camp, hidden and untouchable until the player is within 7 of the middle. They then appear 9 out, all round her. A ring of boulders 11.5 out is the sign to look for. Flying does not avoid them.
- After 30 s with no fight, the screen says which way the nearest enemy lies.
- **Chests:** one at each camp and two hidden in the country. Walk up to open. Each holds 1–2 ingots of one rarity (45%), an item (30%) or a Healing Rune (25%); rarities roll as for drops. Ingots and items go into the run’s loot (below).
- **Healing Rune:** restores 1 spent Healing Charge, never above the maximum. If charges are full it stays in the chest for later.
- Numbers in `scripts/battle/exploration.gd`.

#### Exploration runs
- A run starts at level 1 and goes to level 10. Each level is newly generated country at the same place.
- **Red portal:** somewhere on every level below 10, always open, marked by a red beam. Walking into it goes to the next level; nothing has to be beaten first.
- **Difficulty:** each level past the first adds 20% enemy HP, 10% enemy damage and an 8% chance of a minion being one tier higher (`scripts/roster.gd`).
- **Carried over:** HP and spent Healing Charges. Minions arrive fresh on each level.
- **Clearing a level** (every camp, patrol and ambush) pays a win’s drops and 50 Crystals into the run’s loot. Below level 10 the run goes on; clearing level 10 wins it.
- **Fortress Portal:** B, then 5 s of standing still, ends the run with all loot kept. Any hit (blocked or parried too), stun, movement or action interrupts it.
- **Defeat:** a random half of the run’s items and ingots is lost, and half its Crystals (`scripts/run.gd`). Quitting from the pause menu loses all of it.
- A run counts as one battle for each minion brought.

## Arena
Circle of radius 22, generated for each match from a biome and a seed (`scripts/arena.gd`). Cover and hills come in pairs turned 180° about the centre, so both sides are equal. 6 to 8 pairs of cover, at least 2.2 apart, never on a starting spot.

| Biome | Setting | Cover | Used by |
|---|---|---|---|
| Meadow | Outdoors, hills | Walls, crates, boulders, trees | Training yard, Oakhaven, all of the Elven Isles |
| Desert | Outdoors, hills | Walls, boulders, cacti, pillars | Silverport |
| Snow | Outdoors, hills | Walls, boulders, pines, ruins (`scripts/ruins.gd`) | Random picks only |
| Brimstone | Outdoors, hills, smoke-filled sky, sun 20° up | Walls, boulders, obsidian spikes, pillars | Duelling ground, Cinder hollow, Broken watchtower, Ashfall crossing, Bone bridge, Sulphur gate, Sulphur pits, the four passes |
| Dungeon | Indoors, flat | Walls, crates, pillars | Sunken crypt, Obsidian keep |
| Lava cavern | Indoors, low hills | Boulders, obsidian spikes, pillars | Ember mine, Wyrm's maw |

Co-op and Versus pick a biome at random. Lava is scenery and does no damage.

Ground, walls, rocks, crates and trunks are textured, and each outdoor biome has a photographed sky (CC0, `assets/environment/CREDITS.txt`). Outdoors the sun is light orange, 15° above the horizon (20° in Brimstone) and mostly side on to the two starting sides. Shadows are cool blue and long, and soften the further they fall from what casts them. The sky’s photographed sun is dimmed and the low one drawn in its place (`scripts/low_sun_sky.gdshader`). Brimstone turns the photographed sky to volcanic smoke, and its ground has sulphur stains and glowing cracks (`scripts/brimstone_ground.gdshader`), which do no damage. Without that folder the flat colours and the plain sky come back.

## Crystals
The one in-game currency. It buys stat ranks. It is gained by exploring the world and defeating enemies. So far only winning a duel or co-op match gives Crystals (50 per player); exploration is not built yet.

## Loot
Each win against the computer drops at least one item per player, of a random type (Sword, Bow, Prism, Helm, Armor, Pants, Gloves, Boots, Ring or Amulet), with random different stats. Weapons share the rarities, stats and naming of gear. Their bonuses count whichever weapon is in hand. Versus and Training drop nothing.

**Extra Commons:** every win adds 2 Common items, and each enemy minion beaten on the world map has a 30% chance to leave one (`scripts/fortress/loot.gd`). The latter is kept like chest loot.

Beaten minions add a chance of **bonus items**: 2% per tier point (Common 1, Uncommon 2, Rare 3, Epic 4, Legendary 5), added over the whole battle. Past 100% one bonus item is sure and the rest is the chance of another. Enemy heroes add nothing. Bonus items roll rarity like any drop.

| Rarity | Colour | Drop chance | Stats | Size of each |
|---|---|---|---|---|
| Common | White | 55% | 1 | 1× |
| Uncommon | Green | 27% | 2 | 1.25× |
| Rare | Blue | 12% | 2 | 2× |
| Epic | Purple | 5% | 3 | 2.5× |
| Legendary | Orange | 1% | 4 | 3× |

1× is about one upgrade rank (2% for critical chance), and each roll varies by ±25%. A block charge is always +1 and only rolls on Epic and Legendary.

### Item names
As in Diablo, each bonus is a prefix or a suffix and adds a word to the name. An item has at most 2 of each, so a Common has one of either and a Legendary has two of both. Rarity is shown by colour. A stat always uses the same words. With two on a side, they are named in the order below.

| Prefix stat | Alone or first | Second |
|---|---|---|
| Parry window | Master | Duelist's |
| Crit chance | Keen | Hawk's |
| Crit damage | Cruel | Executioner's |
| Block charge | Stalwart | Sentinel's |
| HP | Royal | King's |
| Stamina | Tireless | Ox's |
| Stamina regen | Vigorous | Druid's |

| Suffix stat | Alone or second | First of two |
|---|---|---|
| Move speed | Stride | Swift |
| Flight speed | Gales | Soaring |
| Flight cost | Feathers | Weightless |
| Dash distance | Reach | Lunging |
| Dash cooldown | Evasion | Nimble |
| Attack cooldown | Frenzy | Furious |
| Attack damage | Assault | Brutal |

Example: **Master King's Ring of Swift Assault** is parry window, HP, move speed and attack damage.

## Fortress (lobby)
The player's base between battles. Click a building or its sign; Esc closes it. Five modules, with no levels: everything each one does is always available.

The courtyard is realistic, not cartoon: scanned CC0 models (`assets/fortress/CREDITS.txt`) and buildings put together in code from photographed textures (`scripts/fortress/masonry.gd`). A smithy with an open forge for the Blacksmith, a stone tower under a slate spire for the Scholar, a golden-roofed house with chests for the Vaultkeeper, a table with a model of the land for the World map and a crypt for the Monster Forge, inside stone walls with a gate and corner towers.

| Module | Now | Later |
|---|---|---|
| Blacksmith | Full screen: melting and forging (below) | Weapon upgrades |
| Scholar | Full-screen character setup and stat upgrades (below) | Unlocking and improving abilities |
| Vaultkeeper | Full-screen stash with an effect filter; discards items (below) | Trading |
| World map | Draggable, zoomable world of five realms (see World map); friends panel | The other four realms, per-place arenas |
| Monster Forge | Full screen: creating, upgrading and naming minions, and naming their covens (below) | Upgrades above Uncommon; more ways to command them |

A new profile has 100 Crystals. Progress is saved in `user://fortress.cfg`.

### Blacksmith: gear crafting
- **Melt:** any weapon or gear that no hero has equipped becomes 1 ingot of its own rarity.
- **Melt All Unequipped Common Items** and **Melt All Unequipped Uncommon Items:** each button melts everything of its rarity that is not worn, weapons included, into ingots of that rarity.
- Items are listed lowest rarity first, then alphabetically by name within a rarity.
- A 2D full screen. Done or Esc returns to the fortress.
- **Forge:** 4 ingots of one rarity become 1 item of the next rarity up. The player picks the item type (Sword, Bow, Prism, Helm, Armor, Pants, Gloves, Boots, Ring or Amulet); the stats roll as they would on a drop of that rarity. The new item is shown in a popup.
- **Forge an ingot:** choosing Ingot as the type turns 4 ingots of one rarity into 1 ingot of the next rarity up (4 Common make 1 Uncommon).
- Legendary ingots can be collected but not forged yet, as nothing is above Legendary.
- Melting and forging cost no Crystals. Ingots are saved with the profile.

### Vaultkeeper: the stash
A 2D full screen. Done or Esc returns to the fortress.

- Items are listed by rarity, Legendary first, then alphabetically by name within a rarity.
- **Filter by effect:** All effects, Attack (damage, cooldown), Block and parry (charges, window), Critical hits (chance, damage), Dash (distance, cooldown), Flight (speed, cost), HP, Move speed or Stamina (total, regeneration). An item with several bonuses shows under each filter that applies.
- A worn item says who wears it ("Worn on Wyverness"). Items that nobody wears can be discarded.

### Scholar: character setup
A 2D full screen with two tabs, Character and Abilities. Done or Esc returns to the fortress. Choices save at once.

- **Character:** Wyverness or Elsavier.
- **Abilities (own tab):** every ability, shown by icon and name in a column for its affinity; hovering shows its description and cooldown. It is a list, not a skill tree: all are available. Click Q, E or R, then an ability. Picking one already in another slot swaps the two. Any character can use any ability.
- **Weapons:** one melee (Sword) and one ranged (Bow or Prism). Each slot takes items from the stash. An empty slot is the basic weapon, with no bonuses.
- **Gear:** Helm, Armor, Pants, Gloves, Boots, two Rings and Amulet. Each slot takes items from the stash. Items have no look yet.
- **Stats:** all gameplay stats, each with a button to buy its next rank.
- **Hero record:** under the character, that hero's counts (see Hero tracking).
- **Per hero:** weapons, gear and stat ranks belong to the chosen character. An item can only be on one hero; picking one the other hero wears moves it.

### Monster Forge: minions and covens
A 2D full screen. Done or Esc returns to the fortress.

- **Create:** 10 Common ingots make 1 Common minion, a Succubus (always female) or an Incubus (always male). Only Commons can be created. It costs no Crystals.
- **Names:** each minion gets a random name, which the player can change at any time. Minion and coven names show as fixed text with a small Edit button. Enter, Save or clicking elsewhere keeps a new name; Esc drops it.
- **Covens:** a coven is like a platoon of one kind. There are 2 slots. The first minion of a kind founds its coven, with a random fantasy name that the player can change. Later ones of that kind join it. A coven holds at most 10 minions.
- **Basic attack:** set by kind and cannot be changed. A succubus's is always ranged (prism) and an incubus's always melee (blade). Rare and higher minions can still have any ability.
- Minions and covens are saved with the profile, shared between the heroes.
- **Upgrade:** a Common minion with 50 Power or more can be made Uncommon for 20 Uncommon ingots. The **Upgrade** button appears beside the rarity once the minion has the Power, and can be pressed once there are enough ingots. The minion keeps its name, battles and kills, and fights at the Uncommon tier (see Minion tiers).
- **Name colour:** a minion's name is shown in the colour of its rarity.
- **Later:** upgrades to Rare and above, with ingots of higher rarities.

### Bringing covens into battle
- On the world map, **Bring minion covens** is in the window for the chosen place (not for Training). It is off at first and the choice is saved.
- All minions of both covens come, at their own tier. A blue ring at the feet marks your own.
- They fight the nearest enemy and otherwise follow you. In exploration they leave a camp alone until it has noticed you.
- If your hero falls, the battle is lost, even with minions standing.
- A minion that falls in battle is not lost from her coven.
- Each minion keeps a count of the battles she or he has been brought into. It goes up when the battle is won or lost, fallen or not, but not if the player quits part way. It is saved and shown at the Monster Forge; it counts towards Power.
- Each minion also counts **kills**: enemies it dealt the last hit to. Shown at the Monster Forge, and kept even if the battle is quit.
- **Power:** a minion's battles plus its kills, in its own column at the Monster Forge, where each coven lists its minions from highest to lowest Power (equals in the order they joined). It unlocks upgrades; nothing in a fight uses it.
- Co-op and Versus do not bring minions.

## World map and minions
Clicking a place opens a small window with its name, a description, its enemies (totals over all waves or camps), the choice to bring minions, **Start battle** and **Close**. Esc also closes the window.

Each location is a battle (see Battle types): minions only, one enemy hero only (Duelling ground), or one hero plus minions. Never more than one enemy hero. Minions are three quarters the size of a hero of the same form: succubi use the prism and incubi the blade. A Common one has 22 HP, 45% damage and a 2.5× cooldown. Incubi (Elsavier's form) have 36 HP, 60% damage, a 2.9× cooldown and speed 3.7. The player's own minions ignore these speeds and the tier speed multiplier: their movement speed always equals the player character's, ranks and gear included. Beat every enemy to win. A beaten minion does not kneel: her body falls as a ragdoll, thrown according to the blow (a blade spins her, an arrow or prism shard tips her over, spells and Cleave fling her, Ground slam launches her; momentum adds 35% more force), and lies there for the rest of the battle. Bodies block nothing. Numbers for the falls are in `scripts/ragdoll.gd`. Numbers live in `scripts/minion.gd` and `scripts/world/locations.gd`.

### Minion tiers
Each minion rolls a tier when the battle is made, with the loot drop chances (chests aside). Armour and wings take the tier's rarity colour in place of the enemy red. The multipliers apply to the Common numbers above, incubus or not.

| Tier | Chance | HP | Damage | Attack cooldown | Speed | Dash (cooldown) | Abilities | Ability damage |
|---|---|---|---|---|---|---|---|---|
| Common | 55% | 1× | 1× | 1× | 1× | No | 0 | - |
| Uncommon | 27% | 1.35× | 1.15× | 0.93× | 1.05× | No | 0 | - |
| Rare | 12% | 1.8× | 1.35× | 0.85× | 1.1× | 4 s | 1 | 50% |
| Epic | 5% | 2.5× | 1.6× | 0.77× | 1.15× | 3 s | 2 | 65% |
| Legendary | 1% | 3.5× | 2× | 0.68× | 1.25× | 2.2 s | 3 | 80% |

- Abilities are random and different, and use the AI's wind-up warning. Ability damage is a share of a hero's; stuns, slows and knockback are unchanged.
- Dash follows the hero rules (stamina, momentum, 6 damage on contact). A minion dashes out of the way of shots (25% / 40% / 55% by tier), an incubus to close in from 4 to 9 away, a succubus to get away from under 4.
- A minion with a ready ability that needs close range walks in to use it.
- Minions aim better than a computer hero: at the middle of the body, leading a running target, with little random miss. Numbers in `scripts/minion.gd`.

## Modes and match flow
- **Duel:** “Engage!” with a soft chime, then the fight starts. At the end the loser kneels, the winner bows, the camera swings to the side, then the results screen appears.
- **Training:** three stationary scarecrows that show damage numbers and never die.

## Results screen
Shown at the end of every fight except Training (a whole exploration run is one fight, and going home by Fortress Portal ends it). A battle quit from the pause menu shows none.

- **Kills:** every allied hero and minion, fallen or not, with the enemies each dealt the last hit to. An exploration run adds up all its levels. In Versus only your own hero is listed.
- **Acquired:** Crystals, ingots counted by rarity, and every item with its bonuses, best first. After a lost run it lists what was kept, and says what was lost.
- Continue returns to the fortress. Online, the host has Rematch and Leave.

## Hero tracking
Saved for each hero and shown at the Scholar.

- **Battles:** fights seen through, won or lost, Training aside. A run counts as one.
- **Heroes defeated** and **Minions defeated:** enemies the hero dealt the last hit to. Kept even if the battle is quit (an online guest's are saved only when the fight ends).
- **Levels cleared:** exploration levels where every enemy fell. Kept even if the run is then lost or quit.

## Multiplayer
Two players, joined by a five-character share code from the World map. These rules are a first pass.

- **Co-op:** both players against two AI opponents. A fallen player stays down; the match ends when a whole side is down. Each player earns 50 Crystals for a win.
- **Versus:** one player against the other. No Crystals.
- No friendly fire: attacks and shots pass through team mates.
- You always see yourself in blue, a team mate in teal and enemies in red.
- Online there is no hit freeze and Esc does not pause.
- The host can offer a rematch.

The host's game runs the rules. A guest sends her loadout, upgrades and gear when joining, then only her controls, and draws what the host reports. A small relay (`scripts/net/relay.gd`) gives out codes and passes messages between the two.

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
