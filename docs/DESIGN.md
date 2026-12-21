# Pardon My Parcel - Design Direction

Status legend: **BUILT** = playable in this repo now, **NEXT** = designed, buildable on the current architecture, **LATER** = needs networking/backend or proven core loop first.

---
## 1. The signature mechanic: "The Shared Parcel"

> Every parcel is a physical *character* with one readable rule, and carrying it is a **shared physical act** that ties players together.

- Carriers are tethered to the box (average of hold points, strain limit, speed penalty when under-staffed). Two people carry a safe; one person steadies a lit bomb; three people wrestle a Black Hole Box.
- The parcel's rule is visible from across the street (balloon = floats, bomb = dial, safe = "TOO HEAVY!"), so a new player understands it in 2 seconds and a veteran invents tricks with it for 200 hours.
- **Why it is hard to confuse with another game:** Overcooked's shared object is a *kitchen*; Moving Out's is *furniture* (inert); Human Fall Flat's is *the world*. In PMP the shared object is a *misbehaving comedian you must keep alive and on schedule*. Screenshots are instantly recognisable: a courier clinging to a floating box while a granny shakes her cane.

**Rule for every new feature:** if it does not make a parcel funnier, make carrying more cooperative, or make the city react to parcels, cut it.

## 2. What complements what (and what to hold back)

| Idea | Verdict | Reason |
|---|---|---|
| Physics comedy + unpredictable parcels + co-op | **Core** | These three are one system: parcels create the physics, physics creates the comedy, co-op is the fix. |
| AI Director (rule-based) | **Keep** | Cheap, makes every shift different. BUILT (v1, 3 events). |
| Living city (memory + reactions) | **Keep, small** | BUILT (5 townsfolk, persistent crash memory, barricades). Grow by adding *reactions*, not systems. |
| Reality glitch events | **Keep, curated** | BUILT: low gravity, slippery, rush hour. Add 1 new event per release; each must be readable in 2 s. |
| Replay highlights | **Keep (high value/low cost)** | Free marketing. NEXT. |
| HQ / league | **Defer** | Only worth building once shifts are fun. Needs backend. LATER. |
| Delivery Royale / Heist | **Defer** | Needs dedicated server, anti-cheat, balance. They would dilute the co-op identity if built first. |
| LLM NPCs | **Avoid** | Latency, cost, moderation, unpredictability. Hand-written lines + memory counters give 95% of the charm. |

Complexity trap to avoid: glitch events *and* weather *and* traffic AI *and* parcel rules all interacting. Budget: at most **one glitch event + one special parcel rule** active at a time.

## 3. AI taxonomy used here

| Kind | Used for | Example |
|---|---|---|
| Traditional game AI (state machines, steering) | Robot helper, townsfolk, later traffic | `helper_bot.gd` (follow / fetch / join the safe) |
| Rule-based procedural systems | Director, city memory, parcel selection, tips | `director.gd`: weighted events, fairness gates |
| Machine learning | **None needed.** Optional later: tune Director weights offline from telemetry | - |
| Generative AI | **None at runtime.** Optional offline: draft NPC barks/jokes that a human curates | - |

## 4. Systems: implementation detail

| System | Gameplay implementation | Physics | Multiplayer sync | Server vs client | AI | Perf | Complexity / Risk |
|---|---|---|---|---|---|---|---|
| **AI Director** BUILT v1 | Every 30-45 s picks an event from weights computed from crash heat, time since last delivery, skill, live bombs. | Events change gravity/friction constants. | Server picks event + seed; clients apply. Only 1 small message. | Server authoritative (prevents desync). | Rule-based. | ~0 | Low. Risk: tuning. Log events + outcomes to retune weights. |
| **Living City** BUILT v1 | Townsfolk with kind, lines, memory counters (`CityMemory`, saved to a file). Shopkeepers escalate: greeting -> warning -> barricade. | Barricade = static collider. | Memory is *per crew*; server stores it, sends on join. NPC positions are cosmetic, client-simulated. | Server owns memory; clients own NPC animation. | State machines. | 5 NPCs trivial; up to ~40 OK with no collision. | Low-Med. Risk: memory growing unbounded -> decay per week. |
| **Glitch events** BUILT 3 | Timed global modifiers + banner. | Gravity multiplier (force on loose bodies), friction multiplier on characters. Moving buildings / portals / giant-tiny need kinematic bodies and teleports: **NEXT**, budget 2 per month. | Server triggers; clients apply deterministic modifiers. Giant/tiny needs scaled collision: risky in sync. | Server. | Rule-based. | Low | Med for portals/giant (collision + camera). |
| **Parcels** (20 below) | Subclass of `Box` overriding `_configure/_decorate/_loose_process`. | Rigid body + a few forces (`apply_central_force`) or scripted joints. | Authoritative physics on host (listen-server) or server; clients interpolate. Carry state = list of holders (tiny). | Host/server simulates; clients predict own character only. | Mostly none; Escape Box / Alien Egg use steering. | Keep <= 12 active rigid bodies per crew. | Low per parcel; Med for those spawning creatures. |
| **Replay** NEXT | Record last N seconds of transforms (ring buffer, 10 Hz) for players+boxes + tagged events (big crash, bomb, save, ragdoll). After shift, play top 3 tagged windows with a free camera and slow-mo. | Replay uses recorded transforms, no re-simulation. | Local per client (each sees their own cut); share = short video via OS share sheet. | Client. | Event scoring = rule-based (impact size, near-miss, parcel value). | ~2 MB per shift. | Med. Risk: video export on Android (use screen-recording API or share a replay file). |
| **HQ** LATER | Hub scene: van customisation, trophy shelf, mini-games reuse parcel physics. | Same engine. | Needs lobby + persistence service. | Server stores cosmetics/achievements. | Idle NPCs only. | Low | High (backend, moderation, saves). Do after launch. |
| **League** LATER | Weekly seeded shift (same seed = fair comparison), crew rankings, funny awards. | - | Submit result + replay hash. | Server validates by re-simulating seed, or accepts cosmetic-only stakes. | - | - | Med-High. Cosmetic rewards only; no streak penalties; no daily login. |
| **Modes** | See section 6. | - | - | - | - | - | - |

## 5. 20 additional parcels (all distinct mechanics)

Built already: Parcel, Heavy Safe, Helium Box, **Panic Parcel** (bomb crate).

| # | Parcel | Look | Mechanic + physics | Co-op challenge | Failure | Funny outcome |
|---|---|---|---|---|---|---|
| 1 | Black Hole Box | Matte black cube, swirling rim | Pulls loose rigid bodies within 5 m (`apply_central_force` toward it) | Keep it away from other parcels while crossing the warehouse | Swallows nearby parcels (they respawn damaged) | Your own cake orbits the box |
| 2 | Alien Egg | Spotted egg in foam | Warms up while held (heat meter); hatches after 25 s of carrying | Pass it between players to keep it cool | Creature escapes, steals a parcel | Chase a chicken-sized alien through the bakery |
| 3 | Magnetic Box | Horseshoe-magnet stickers | Attracts metal props (cans, lamps, other safes) | Carry along a road with metal obstacles | Gets stuck to the van and has to be pried off | Lamp posts follow you |
| 4 | Quantum Box | Glitchy translucent cube | Swaps position with a random crew member every 12 s | Predict swaps, place players at drop zone | Lands in a hedge | You suddenly carry nothing / two boxes |
| 5 | Aquarium Box | Glass tank with fish | Water level falls when tilted > 25 deg (water = a number; fish visual) | One person walks, one stabilises | Fish flops out | Goldfish "delivered" in a puddle |
| 6 | Escape Box | Box with cartoon legs | Wanders away when not held (steering AI, avoids players) | Corner it with 2 players | Runs into traffic zone | Parade of couriers chasing a box |
| 7 | Jelly Cube | Wobbling pink jelly | Soft-body fake (spring-damped scale/rot), squishes through gaps | Needs lateral steadying | Splits into 2 mini jellies | Bouncy chaos at the drop mat |
| 8 | Ice Block | Blue block | Melts continuously; faster in sun, slower in shade | Route through shade, hand to teammate | Melts to a puddle | Slip hazard left behind |
| 9 | Grandfather Clock | Tall clock | Tall + top-heavy (high COM), chimes loudly (wakes NPCs) | Carry upright in tandem | Falls over, rings | Everyone covers ears |
| 10 | Cactus Crate | Spiky pot | Damages carrier "grip" (drops after hits) | Alternate carriers | Prick -> instant drop | Hop-and-yelp relay |
| 11 | Piano | Upright piano | 3-4 carriers; each step plays a note | Sync steps (rhythm) | Out-of-sync = discord, drops | Accidental song |
| 12 | Bouncy Castle | Deflated castle bundle | Bounces everything off it; players can bounce on it | Place it as a trampoline to hop a wall | Rolls away | Couriers ping-pong over a fence |
| 13 | Rocket Parcel | Fireworks crate | Thrusts in a random direction every few s | One steers, one counters | Launches into the sky | Rocket-riding courier |
| 14 | Soup Pot | Pot of soup | Spills on tilt, leaving slippery puddles | Keep level | Empty pot, slippery street | Whole crew skids |
| 15 | Mirror | Large mirror | Fragile (huge damage on any hit), reflects light on the street | Perfect handling | Shatters, 7 years bad luck (slippery event) | Slow-motion tiptoe |
| 16 | Beehive | Wooden hive | Bees (particles) chase the carrier when shaken | Decoy runner + carrier | Bees hit carrier, forced sprint | Sprint with a buzzing cloud |
| 17 | Sleepy Dragon Egg | Big scaly egg | Sleeps; loud noise (crash/bomb) wakes it, it breathes fire | Quiet route | Burns nearby boxes | Dramatic tiptoe |
| 18 | Gravity Gadget | Chrome ball | Flips local gravity in a 3 m bubble | Feed player through the bubble | Items fall upwards | Courier on the ceiling |
| 19 | Mystery Box | Question-mark gift | Random behaviour of another parcel at pick-up | Adapt on the fly | Unlucky roll = hardest rule | "It's a safe this time!" |
| 20 | Time Capsule | Brass capsule | Slows time near it (time scale 0.6 in radius) | Move fast in the slow bubble | Bubble expands when dropped | Slow-mo slapstick |
| 21 | Pizza Stack | 6 pizza boxes | Each box is a rigid layer that can slide off | Two catch/balance | Pizza avalanche | Tower of cheese on the road |

Rule: each row changes **what the players must do**, not just the mesh.

## 6. Game modes (each has one clear objective)

| Mode | Objective | Why play | Needs | Risk |
|---|---|---|---|---|
| **Standard Shift** BUILT | Deliver all parcels before the clock; tips for condition/time | Core co-op loop | - | - |
| **Impossible Delivery** NEXT | One absurd parcel (Piano + low gravity) down a long route | Streamer-friendly, short | Authored route | Low |
| **Special Co-op Missions** NEXT | Story-ish authored shifts ("Wedding Day": 1 cake, 1 piano, 1 ice sculpture) | Variety + tutorials | Level scripts | Low |
| **Competitive Races** NEXT | Two vans race the same route with the same parcel seed | Friendly rivalry | Split-screen or online | Med |
| **Monster Delivery** LATER | Deliver *to* monsters at night; parcels are food | Tone variety | New art | Med |
| **Parcel Heist** LATER | Asymmetric: steal parcels from a rival crew's route | Replay value | Server | High |
| **Delivery Royale** LATER | 16 players, one shrinking town, golden parcels | Hype | Dedicated servers, anti-cheat | Very high |

## 7. Why players return after hundreds of sessions (design checklist)

- **Different every shift:** random parcel mix + Director events + city memory + (NEXT) weekly seeded shift.
- **Failure as funny as success:** Panic Parcel *explodes your tip but launches everyone* and the replay highlights it; the results screen has awards like "Butterfingers" and "Demolition Expert".
- **Meaningful cooperation:** safe needs two; a second carrier halves a bomb's fuse speed; the robot joins automatically when solo.
- **Friendly competition:** weekly league with cosmetic prizes only.
- **Discoverable secrets:** hidden parcels (Mystery Box), NPC lines that change with city memory, rare cosmetic hats from silly awards.
- **Ethical retention:** no daily-login streaks, no loss-aversion timers, no energy gates, no pay-to-win; everything earnable by playing, cosmetics only.

## 8. What is implemented in this repo right now

Phase 1-5 prototype + : cel-shaded outlined art, new courier from concept art, robot helper, Heavy Safe, Helium Box, **Panic Parcel**, AI Director v1 (low gravity / slippery / rush hour), 5 townsfolk with persistent memory and shopkeeper barricades, procedural audio, touch controls.
