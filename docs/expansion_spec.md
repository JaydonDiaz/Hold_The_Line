Hold the Line — Major Gameplay Expansion and Systems Overhaul
Project Overview
I want to begin a major expansion of Hold the Line that builds upon the game's existing foundations. The goal is to improve tactical depth, army composition, battlefield variety, campaign storytelling, player attachment to individual soldiers, and long-term replayability.
Hold the Line already has an extensive selection of troops, emplacements, upgrade paths, enemies, factions, campaign missions, battle types, abilities, and environmental mechanics. Rather than continually expanding the playable troop roster, I want to make the existing content more interconnected, meaningful, and enjoyable.
The game's central identity should remain focused on commanding an army of living soldiers who fight, protect one another, fall in battle, recover, and work together to hold defensive positions against overwhelming enemy forces.
General Development Instructions
Before implementing anything:

* Review the entire existing codebase and game architecture.
* Review the current game data, campaign, codex, unit upgrade paths, enemy behaviors, faction identities, battle types, and existing gameplay systems.
* Identify systems that already partially support the features described below and expand upon them rather than creating redundant implementations.
* Preserve existing functionality, campaign progression, save compatibility wherever possible, and established lore.
* Do not remove or replace existing content unless necessary to resolve a direct conflict with a new mechanic.
* Use reusable, data-driven systems wherever possible.
* Maintain consistent visual styling with the existing game.
* Consider performance during late-game battles involving large numbers of troops, enemies, projectiles, abilities, and status effects.
* Ensure new systems work across all applicable game modes.
* Update tooltips, tutorials, descriptions, and the codex whenever new mechanics are introduced.
* Implement the following features in phases, testing each phase before proceeding to the next.
* Maintain a development checklist documenting completed features, outstanding tasks, balancing concerns, and known issues.

Important Roster Restrictions
Do not introduce any additional standard playable troop types.
The existing 10 troop types are sufficient. Instead, expand their tactical capabilities, upgrade interactions, and individual identities.
The only new standard emplacements that should be introduced are:

1. Beacon Tower
2. Runic Gateway

New enemy types, regional bosses, elite enemy variants, and unique campaign champions are permitted. Campaign champions should be special characters based on existing troop archetypes rather than additional standard recruitable troop classes.
All numerical values suggested throughout this document are initial balancing proposals. Adjust them where appropriate after examining the existing game balance.
Phase 1 — Core Tactical Systems and Quality of Life
1. Individual Troop Veterancy
Introduce an individual veterancy system that exists independently of the current campaign-wide troop experience and Training Grounds systems.
Each individual soldier should accumulate experience based on their battlefield accomplishments and survival.
Veterancy Ranks
Introduce five ranks:

* Recruit: Standard unit statistics.
* Seasoned: Small improvements to health and damage.
* Veteran: Further improvements to combat effectiveness.
* Elite: Improved attack speed, recovery, and role-specific effectiveness.
* Legendary: Access to a unique passive ability appropriate to the troop's role.

As an initial balancing target, Seasoned units could receive approximately 5% improvements to core statistics, while Veterans could receive approximately 10%. Avoid excessive scaling that overshadows the existing upgrade paths.
Role-Based Experience
Experience should be awarded for performing the troop's intended role, not simply landing killing blows.
Examples include:

* Knights: Damage absorbed, enemies defeated, and allies protected.
* Pikemen: Enemies intercepted, charges stopped, and successful supporting attacks.
* Archers: Damage dealt and priority enemies eliminated.
* Mages: Magical damage and effective spell usage.
* Assassins: Priority targets eliminated and successful assassinations.
* Healers: Health restored, allies revived, and damage prevented.
* Bards: Effective buffs, debuffs, and support provided.
* Alchemists: Damage and status effects applied.
* Frost Witches: Enemies frozen, slowed, or shattered.
* Martial Artists: Enemies defeated, attacks avoided, and successful martial techniques.

Adapt these criteria to the actual existing abilities of each troop.
Prevent experience farming through artificial damage, unnecessary healing, repeated harmless status effects, or other unintended behaviors.
Legendary Abilities
Each troop type should have an appropriate Legendary passive ability.
Examples:

* Knight — Last Stand: Gains temporary damage resistance when critically wounded.
* Pikeman — Unbreakable Line: Performs an enhanced interception attack against an approaching enemy.
* Archer — Perfect Shot: Periodically fires a particularly powerful and accurate shot.
* Assassin — Killing Instinct: Successful assassinations partially reduce relevant ability cooldowns.
* Healer — Refuse to Fall: Grants temporary protection to a revived ally.
* Mage — Arcane Mastery: Periodically enhances a spell.
* Martial Artist — Perfect Form: Successfully avoiding attacks temporarily improves combat effectiveness.

Create corresponding abilities for all remaining troop types.
These abilities should complement existing upgrade paths without replacing or duplicating their defining mechanics.
Individual Troop Identity
Give individual troops randomly generated, faction-appropriate names.
Track lifetime statistics for each individual troop, including applicable values such as:

* Recruitment wave or mission.
* Enemies defeated.
* Damage dealt.
* Damage absorbed.
* Healing performed.
* Allies revived.
* Times downed.
* Times revived.
* Waves survived.
* Battles survived.
* Current veterancy rank.
* Notable battlefield accomplishments.

Display this information in an expanded troop inspection panel.
Troops should retain their veterancy when downed and subsequently revived. Permanent death should permanently remove that soldier and their accumulated experience.
In game modes where individual troops persist between battles, their names, statistics, and veterancy should persist as well.
Do not allow individual veterancy to replace existing campaign-wide unit progression.
2. Mechanical Formation Bonuses
Expand the existing formation system so that formations provide situational tactical advantages rather than merely organizing unit positions.
Introduce or improve the following formations:
Shield Line

* Improved frontal protection.
* Knights protect ranged and support troops behind them.
* Reduced effectiveness against flanking enemies.

Phalanx

* Improved interception and resistance against advancing enemies.
* Pikemen provide supporting attacks from behind the frontline.
* Reduced mobility while maintaining formation.

Wedge

* Improved offensive momentum and ability to penetrate enemy formations.
* Useful when advancing or counterattacking.
* Vulnerable along its sides.

Defensive Square

* Protects vulnerable troops positioned in the center.
* Provides defensive coverage from multiple directions.
* Vulnerable to concentrated area-of-effect attacks.

Skirmish Line

* Increased spacing between troops.
* Reduces vulnerability to explosions, piercing attacks, chain lightning, and other area attacks.
* Creates gaps that faster enemies may exploit.

Column

* Improved organization and efficiency while repositioning.
* Vulnerable to piercing attacks and concentrated frontal damage.

Crescent

* Allows troops to surround and concentrate attacks against approaching enemies.
* Provides strong coverage along its sides.
* Risks enemies breaking through the center.

Formation Behavior Requirements
Formation bonuses should depend on troops actually maintaining their assigned positions and meeting appropriate composition requirements.
Do not grant bonuses simply because a formation is selected.
Integrate formations with:

* Existing movement restrictions.
* Guard areas.
* Targeting priorities.
* Target locking.
* Group movement.
* Existing unit-specific formation abilities.
* Enemy collision and pathfinding.

The Pikeman's Phalanx-related upgrades should retain their identity and provide additional benefits beyond the standard formation system.
Allow formations to become disrupted through movement, casualties, knockback, enemy breakthroughs, and battlefield hazards.
3. Advanced Troop Orders
Expand the existing orders system with additional individual and group commands.
New Orders

* Protect Unit: Remain near and defend a designated friendly unit.
* Intercept: Prioritize enemies threatening an objective or defensive position.
* Flank: Attempt to approach enemies from their sides or rear.
* Disengage: Break away from combat without stopping to engage additional enemies.
* Fall Back: Retreat to a designated secondary position.
* Hold in Reserve: Remain at an assigned location until ordered into combat.
* Return to Post: Return to the assigned position after defeating a target.
* Self-Preservation: Retreat when health falls below a player-selected threshold.
* Focus Fire: Selected troops concentrate attacks on a designated enemy.
* Defend the Fallen: Protect downed allies while Healers attempt to revive them.

Targeting and Movement
Preserve the intended functionality of the existing targeting system.
Troops should generally remain committed to their selected targets until those targets die, become invalid, or a higher-priority explicit order overrides them.
Units capable of attacking enemies while passing them should remain able to do so without unnecessarily stopping or abandoning their intended targets.
Movement restrictions and guard areas should remain meaningful.
Units should not constantly switch between competing orders or become trapped in movement loops.
Establish a clear command priority system so that explicit player orders, retreat behaviors, formation requirements, target priorities, and automatic combat decisions interact predictably.
4. Control Groups and Saved Formations
Introduce numbered control groups that allow players to quickly select and command groups of troops.
Include:

* Assigning and reassigning control groups.
* Adding or removing individual troops.
* Selecting an entire group.
* Issuing movement and combat orders.
* Saving preferred formations.
* Recalling saved formations.
* Assigning group rally points.
* Quickly deploying reserve forces.
* Displaying the health and status of grouped troops.

Control groups should remain useful as army sizes increase.
Provide appropriate keyboard shortcuts and interface controls.
5. Pre-Wave Intelligence and Scout Reports
Introduce an intelligence system that provides information about approaching enemy forces before a wave begins.
Reports may include:

* Expected enemy types.
* Estimated or exact enemy counts.
* Incoming warbands.
* Elite enemy presence.
* Potential bosses.
* Enemy spawn locations.
* Primary attack directions.
* Siege threats.
* Threats to specific objectives.
* Environmental hazards.
* Overall estimated threat level.

Initially, reports may be vague or incomplete.
Scouting-related upgrades, Beacon Towers, campaign decisions, and other appropriate mechanics should improve report accuracy.
Intelligence should be generated from actual upcoming wave data rather than inventing threats that do not exist.
Provide useful warnings without automatically solving the tactical challenge for the player.
For example:
A Breaching Party has been spotted approaching the eastern road. Sappers are expected to target your fortifications, while fast-moving Wolves may attempt to bypass the frontline.
Boss mechanics that are intended to surprise the player should not necessarily be revealed in full.
6. Expanded Quality-of-Life Features
Implement or improve all of the following systems where they do not already exist.
Tactical Pause
Allow players to pause combat while issuing orders, selecting troops, reviewing information, and planning movement.
Queued combat actions should execute appropriately when gameplay resumes.
Battle Statistics
Track detailed performance data for troops, emplacements, abilities, and upgrade combinations.
Include relevant statistics such as damage, healing, kills, damage prevented, revives, status effects, ability usage, and objective protection.
Post-Battle Reports
Provide a detailed summary after each battle, including:

* Most effective troops.
* Highest damage dealers.
* Most effective support troops.
* Casualties.
* Causes of troop deaths.
* Damage sustained by objectives.
* Gold earned and spent.
* Significant battlefield accomplishments.
* Veterancy advancements.
* Overall battle performance.

Upgrade Presets
Allow players to save preferred unit builds and crosspath combinations.
Provide a convenient way to apply saved builds to compatible troops, subject to available gold and existing upgrade restrictions.
Battlefield Overlays
Add toggleable overlays for:

* Attack ranges.
* Guard areas.
* Movement restrictions.
* Support auras.
* Enemy routes.
* Hazard zones.
* Formation coverage.
* Objective threat areas.
* Gateway connections.
* Beacon Tower detection ranges.

Upgrade Previews
Show how purchasing an upgrade will affect the selected unit's statistics, abilities, and applicable synergies.
Clearly communicate crosspath limitations and upcoming unlocks.
Threat Notifications
Provide readable, non-intrusive warnings for:

* Downed troops.
* Critically wounded veterans.
* Damaged objectives.
* Defensive breaches.
* Incoming bosses.
* Elite enemies.
* Disrupted formations.
* Destroyed emplacements.
* Dangerous environmental events.

Prevent notification spam during large battles.
Army Overview
Introduce an army management interface that allows players to inspect, filter, sort, and select deployed troops.
Filters should include troop type, veterancy, health, upgrade paths, assigned control group, current order, and battlefield status.
Enhanced Sandbox
Expand the sandbox to allow controlled testing of:

* Specific enemy compositions.
* Individual troop builds.
* Crosspath synergies.
* Formation effectiveness.
* Boss mechanics.
* Emplacement performance.
* Environmental hazards.
* Elite enemy modifiers.

Custom Wave Editor
Allow players to construct custom enemy waves by selecting enemy types, quantities, modifiers, spawn locations, spawn intervals, warbands, and applicable battlefield conditions.
Support saving and loading custom configurations.
Achievements
Introduce achievements for campaign milestones, tactical mastery, unusual army compositions, troop survival, challenges, boss victories, and other notable accomplishments.
Rewards should primarily consist of cosmetics, medals, titles, banners, or codex entries rather than exclusive combat advantages.
Phase 2 — Army Composition, Synergies, and Emplacements
7. Unique Crosspath Synergies
Expand the existing crosspath system so that certain combinations of upgrade paths produce unique mechanical interactions.
The current upgrade restrictions should remain intact.
A synergy should automatically activate when a troop or emplacement reaches the required upgrade combination. It should not require purchasing an additional upgrade beyond the existing limits.
Prioritize combinations involving two Tier III paths, making the decision between a powerful Tier IV specialization and a complementary Tier III/Tier III build more meaningful.
Example Synergies
Mage — Stormblade
Storm III + Spellblade III
Melee strikes build electrical energy, periodically releasing chain lightning from the magical sword.
Mage — Inferno Knight
Fire III + Spellblade III
Magical sword attacks ignite enemies and create brief trails or sweeping arcs of fire.
Assassin — Phantom
Ambush III + Stealth III
Successful Chain Assassinations leave a temporary smoke cloud at the final target, assisting the Assassin in disengaging or concealing themselves.
Pikeman — Iron Phalanx
Spearwall III + Phalanx III
Nearby Pikemen coordinate their interception attacks and provide enhanced defensive coverage.
Alchemist — Plaguebringer
Toxins III + Volatiles III
Enemies killed by qualifying explosive attacks spread poison to nearby enemies.
Bard — Wildsong
Spellsong III + Bewitch III
Enemies caught in appropriate magical effects remain bewitched or otherwise controlled for longer.
Healer — Guardian Angel
Renewal III + Divine Retribution III
Revived allies receive a temporary protective ward.
Synergy Development Requirements
Review all existing upgrade paths and develop meaningful synergies for all 10 troop types and applicable emplacements.
With four paths per troop, there are six possible Tier III/Tier III pairings. Aim to provide a unique identity for each valid pairing rather than limiting the system to the examples above.
Use the actual current path names and mechanics from the codebase. If an example references an outdated path name, adapt it to the appropriate existing path rather than renaming established upgrades unnecessarily.
Each synergy should have:

* A unique name.
* A clear description.
* Defined activation requirements.
* Relevant visual feedback.
* A codex entry.
* Appropriate balancing.
* Compatibility with existing crosspath appearance changes.

Do not make every synergy a simple statistical increase. Prioritize interesting interactions that change how a build functions.
Avoid creating synergies that infinitely trigger themselves or one another.
8. Inter-Unit Combat Synergies
Introduce deliberate interactions between different troop types and battlefield effects.
Examples include:
Frost Witch + Cannoneer
Explosive attacks can shatter frozen enemies, producing additional damage or secondary effects while respecting existing Shattercraft mechanics.
Knight + Pikeman
Knights hold enemies in place while Pikemen provide supporting spear attacks from behind the frontline.
Assassin + Bard
Assassins gain advantages against enemies distracted or controlled by Bewitch.
Mage + Alchemist
Compatible fire effects ignite poison clouds, causing a controlled explosive or burning reaction.
Healer + Martial Artist
Healing helps sustain appropriate Discipline abilities and support effects.
Ballista + Pikeman
Pikemen hold enemies in positions where piercing ballista bolts can strike multiple targets.
Frost Witch + Storm Mage
Slowed enemies become easier to group together with appropriate magical displacement or magnetic abilities.
Assassin + Archer
Enemies exposed or marked by Assassins become appropriate priority targets for Archers and may receive an associated vulnerability effect.
General Synergy Rules
Review the existing roster and identify additional natural interactions.
Synergies should:

* Reward mixed army compositions.
* Encourage positioning and coordination.
* Be understandable through tooltips and the codex.
* Avoid requiring the player to manually activate every interaction.
* Maintain appropriate cooldowns and trigger limits.
* Avoid making specific troop combinations mandatory.
* Respect existing damage, resistance, and status-effect systems.

Use a shared interaction framework rather than implementing every synergy as an unrelated special case.
9. New Emplacement — Beacon Tower
Introduce the Beacon Tower as a nontraditional support emplacement focused on detection, battlefield intelligence, troop coordination, and protective illumination.
Its base functionality should include detecting concealed enemies and providing information about nearby threats.
The Beacon Tower should not simply be another damaging tower.
Path 1 — Illumination
Tier I: Bright Flame
Increases the tower's detection radius.
Tier II: Piercing Light
Improves detection of concealed enemies and reveals them for longer.
Tier III: Revealing Beacon
Revealed enemies become marked, allowing nearby troops to identify and prioritize them more effectively.
Tier IV: Light of the Dawn
Projects a powerful illumination field that makes enemy concealment ineffective within its area and provides enhanced visibility against special enemies and magical obscuration.
Path 2 — Farsight
Tier I: Watchtower
Improves early warning against approaching enemies.
Tier II: Distant Sight
Provides more detailed information about incoming enemy compositions.
Tier III: Strategic Intelligence
Reveals upcoming warbands, elite enemies, attack directions, and other important threats.
Tier IV: All-Seeing Beacon
Provides highly accurate pre-wave intelligence and alerts the player to significant battlefield developments before they become immediate threats.
Path 3 — Signals
Tier I: Signal Fire
Improves communication and coordination for nearby troops.
Tier II: Rallying Flame
Nearby troops recover from formation disruption more efficiently.
Tier III: Coordinated Defense
Improves the ability of allied troops to respond to defensive breaches, group orders, and interception commands.
Tier IV: Call to Arms
Unlocks a powerful periodic or activated rally signal that temporarily improves allied movement, coordination, and defensive responsiveness.
Path 4 — Sacred Flame
Tier I: Blessed Lantern
Provides a minor protective effect to nearby allies.
Tier II: Cleansing Flame
Periodically removes or weakens eligible harmful status effects.
Tier III: Sanctuary Light
Creates a protective illuminated area that assists wounded and downed troops.
Tier IV: Eternal Flame
Creates a powerful sanctuary that protects allies, resists corruption, and significantly improves recovery within its area.
Sacred Flame should complement Healers and existing support mechanics rather than making them unnecessary.
Beacon Tower Requirements

* Provide a unique sprite and upgrade appearance changes.
* Follow existing emplacement construction rules.
* Support the standard upgrade and crosspath system.
* Include appropriate crosspath synergies.
* Integrate with scout reports and enemy concealment.
* Prevent unlimited stacking of identical support effects.
* Avoid revealing scripted information that should remain hidden.
* Introduce the emplacement at an appropriate campaign milestone without disrupting existing progression.

10. New Emplacement — Runic Gateway
Introduce the Runic Gateway as a magical logistical emplacement that allows friendly troops to travel between linked gateway locations.
Its purpose is to improve battlefield mobility, reinforcement deployment, and strategic repositioning, especially on large maps and maps containing multiple defensive objectives.
The Runic Gateway should be associated with the Mage Conclave and unlocked at an appropriate point in the campaign.
Base Functionality

* Players construct at least two gateways.
* Compatible gateways can be linked.
* Friendly troops can be ordered to travel through a gateway.
* Teleportation requires an appropriate activation or transit time.
* Gateways have limited throughput.
* Troops emerge safely near the destination when valid space is available.
* Troops retain their orders, health, veterancy, and upgrades after transportation.

Path 1 — Transit
Tier I: Swift Passage
Reduces teleportation preparation time.
Tier II: Expanded Passage
Increases the number of troops that can travel through the gateway over time.
Tier III: Mass Transit
Allows groups of troops to travel more efficiently and reduces congestion.
Tier IV: Grand Convergence
Supports rapid transportation of large formations, allowing the player to redeploy significant sections of their army.
Path 2 — Stabilization
Tier I: Reinforced Runes
Increases gateway durability.
Tier II: Stable Connection
Improves connection reliability and reduces disruption.
Tier III: Arcane Anchor
Provides strong resistance against enemy interference and magical hazards.
Tier IV: Eternal Gateway
Creates an exceptionally durable gateway capable of maintaining connections under severe battlefield pressure, provided both endpoints remain operational.
Path 3 — Ward
Tier I: Protective Passage
Troops receive brief protection after emerging.
Tier II: Runic Shelter
Provides a stronger defensive ward around the gateway.
Tier III: Restorative Transit
Eligible troops recover a limited amount of health or receive a cleansing effect during transportation.
Tier IV: Sanctuary Gate
Provides substantial temporary protection to transported troops and supports the safe evacuation of vulnerable allies.
Prevent repeated transportation from becoming an infinite healing exploit.
Path 4 — Displacement
Tier I: Repelling Runes
Periodically repels enemies approaching the gateway.
Tier II: Spatial Distortion
Slows or disrupts nearby enemies.
Tier III: Forced Displacement
Unlocks a controlled ability that relocates eligible enemies a short distance.
Tier IV: Reality Fracture
Creates a powerful localized spatial disturbance that displaces, disrupts, and potentially damages nearby enemies.
Bosses and special enemies should have appropriate resistance or immunity to forced displacement.
Gateway Technical Requirements

* Prevent troops from becoming trapped inside destroyed or disconnected gateways.
* Prevent teleportation loops.
* Prevent unauthorized transportation into inaccessible map areas.
* Prevent gateway placement from bypassing scripted campaign objectives.
* Respect troop movement restrictions unless the player explicitly orders relocation.
* Handle blocked destinations and large troop formations safely.
* Provide visible connections and clear destination selection.
* Ensure gateways cannot be exploited to permanently avoid enemies or damage.
* Integrate gateway usage with advanced group orders and army management.

Both new emplacements should follow the game's existing four-path, four-tier structure and support valid crosspath combinations.
Do not introduce any other new standard emplacements.
Phase 3 — Enemy Expansion and Living Battlefields
11. Specialized Enemy Types
Expand the enemy roster with enemies that challenge specific strategies rather than simply increasing enemy health and damage.
Each new enemy should possess a recognizable appearance, distinct behavior, clear battlefield purpose, and understandable counterplay.
Shadowstalker
A concealed enemy that attempts to bypass the frontline and attack vulnerable support troops.

* Prioritizes Healers, Bards, Mages, and other exposed support units.
* Uses concealment until detected or committed to an attack.
* Can be revealed through Beacon Towers and other appropriate detection mechanics.
* Should remain counterable before the Beacon Tower is unlocked, if introduced earlier.

Oathbreaker
A corrupted spellcaster specializing in disrupting allied support effects.

* Temporarily suppresses eligible buffs and wards.
* Can interfere with healing effectiveness.
* Creates opportunities for other enemies to break defensive lines.
* Uses clearly telegraphed abilities.

Avoid permanent or unavoidable suppression of support troops.
Burrower
An enemy capable of traveling underground before emerging.

* Can bypass certain barricades and defensive positions.
* Disturbed terrain telegraphs its underground movement.
* Emerges at valid battlefield locations.
* Becomes vulnerable when above ground.
* Can be intercepted by mobile reserves.

Beast Handler
An enemy that coordinates Wolves and other appropriate beasts.

* Encourages coordinated pack attacks.
* Prioritizes isolated or vulnerable troops.
* Improves the organization of nearby beasts.
* Defeating the handler disrupts these coordinated behaviors.

Runestone Golem
A heavily enchanted enemy with strong resistance to magical damage.

* Vulnerable to appropriate physical attacks.
* Performs powerful, telegraphed attacks.
* Exposes vulnerable runes after certain abilities.
* Encourages mixed physical and magical army compositions.

Siege Crew
An enemy group capable of establishing temporary siege equipment.

* Moves into an appropriate firing position.
* Establishes a siege weapon.
* Bombards fortifications or objectives from a distance.
* Forces players to consider offensive sorties rather than remaining entirely defensive.
* Provides an opportunity to interrupt construction.

The Siege Crew should fulfill a distinct role from Sappers and existing ranged enemies.
Enemy Integration
Integrate these enemies into appropriate:

* Campaign regions.
* Wave compositions.
* Warbands.
* Difficulty levels.
* Classic mode encounters.
* Expedition encounters.
* Custom waves.
* Codex entries.

Do not introduce all new enemies simultaneously in the early campaign.
Preserve the established identities of the existing enemy roster.
12. Elite Enemy Variants
Introduce reusable elite modifiers that can be applied to compatible existing enemies.
Initial modifiers should include:

* Berserk: Becomes increasingly dangerous as health decreases.
* Runebound: Possesses a regenerating magical shield.
* Commander: Coordinates and strengthens nearby enemies.
* Vampiric: Recovers health through successful attacks.
* Unyielding: Possesses increased resistance to crowd control.
* Cursed: Leaves behind a temporary harmful magical zone upon death.
* Frenzied: Moves and attacks faster but is more vulnerable.

Give each modifier distinct visual indicators and inspection descriptions.
Elite modifiers should meaningfully change how enemies behave rather than simply increasing statistics.
Standard gameplay should generally limit enemies to one elite modifier. Multiple modifiers may be explored in higher difficulties or specialized challenges.
Maintain compatibility restrictions so that inappropriate modifiers cannot be assigned to incompatible enemies or scripted bosses.
13. Regional Minibosses
Introduce memorable regional commanders that represent different aspects of the Ogre King's conquest.
Do not replace or fundamentally redesign the existing Ogre King encounters. Preserve the extensive work already completed on him, including his existing mechanics and final campaign encounters.
The Hollowfang — Greenwood
An enormous corrupted wolf that specializes in hunting vulnerable troops.
Potential mechanics:

* Calls additional Wolves from nearby forests.
* Hunts isolated soldiers.
* Retreats into concealment.
* Launches telegraphed ambushes.
* Encourages layered defenses and mobile reserves.

The Iron Butcher — Deepdelve
A heavily armored siege commander.
Potential mechanics:

* Prioritizes fortifications.
* Uses devastating, telegraphed hammer attacks.
* Possesses armor that must be weakened or temporarily bypassed.
* Disrupts defensive formations.
* Creates openings for accompanying siege enemies.

The Mourning Hand — Mercy Vale
A powerful Gravebinder-style commander.
Potential mechanics:

* Corrupts healing zones.
* Summons or resurrects appropriate fallen enemies.
* Attempts to interfere with the recovery of downed allied troops.
* Uses necromantic abilities that make battlefield recovery important.

The Pale Colossus — Frostmarch
A massive frost-covered giant.
Potential mechanics:

* Cracks frozen terrain.
* Alters traversable battlefield routes.
* Summons blizzards.
* Creates localized ice hazards.
* Forces players to reposition defensive lines.

The Forsaken Magister — Arcane Spires
A former member of the Mage Conclave who has become corrupted.
Potential mechanics:

* Teleports between predetermined battlefield positions.
* Cycles between magical disciplines.
* Uses distinct fire, lightning, and arcane attacks.
* Disrupts magical defenses.
* Creates periods of vulnerability between major spells.

Boss Design Requirements
Every boss should possess:

* A recognizable silhouette.
* A unique combat identity.
* Clear attack telegraphs.
* Appropriate sound effects.
* Meaningful counterplay.
* Unique animations.
* Distinct abilities.
* Appropriate campaign dialogue or introductions.
* A codex entry.
* A clear role within the story.

Preserve the Ash Marshal and existing boss encounters.
Integrate regional bosses into the Classic boss rotation and Expedition mode where appropriate, while maintaining the Ogre King's existing major milestone encounters.
14. Interactive Regional Terrain
Expand upon the environmental mechanics already present in Frostmarch.
Each region should possess battlefield features that influence how the player positions and commands their army.
Ashwatch

* Flammable grass and vegetation.
* Fire that can spread across designated terrain.
* Opportunities to contain or avoid spreading flames.

Stonehollow

* Destructible rock formations.
* Rockfalls that temporarily block routes.
* Alternative paths created by clearing obstacles.

Greenwood

* Forests that conceal compatible troops and enemies.
* Ambush opportunities.
* Visibility limitations and detection interactions.

Mercy Vale

* Sacred ground that assists healing and recovery.
* Areas vulnerable to corruption.
* Strategic locations for support troops.

Deepdelve

* Minecart tracks.
* Moving environmental objects.
* Explosive mining deposits.
* Opportunities to alter enemy movement through mining hazards.

Sable Crossing

* Operable floodgates.
* Temporarily flooded river crossings.
* Changing enemy routes.
* Tactical use of bridges and crossing points.

Frostmarch
Preserve and improve the existing thin ice and blizzard mechanics.
Integrate them with the Pale Colossus and other applicable encounters.
The Monastery

* Elevated terrain.
* Defensive ledges.
* Appropriate knockback interactions.
* Chokepoints that reward positioning.

Free Cities

* Operable drawbridges.
* Defensive gates.
* Urban chokepoints.
* Opportunities to open or close alternate passages.

Arcane Spires

* Teleportation rifts.
* Unstable magical terrain.
* Periodic magical disturbances.
* Locations that amplify or interfere with appropriate spells.

Dawnspire

* Collapsing structures.
* Corrupted magical zones.
* Siege-related environmental hazards.
* Battlefield changes caused by major events and boss abilities.

Terrain Requirements
Some features should be directly controllable by the player, while others should occur dynamically.
All dangerous terrain should provide sufficient visual warning.
Ensure terrain changes update pathfinding and do not trap troops or make scripted objectives impossible to complete.
Environmental mechanics should interact naturally with existing abilities when appropriate.
Phase 4 — Campaign Expansion and Faction Identity
15. Optional Campaign Operations
Introduce optional operations that provide strategic advantages in subsequent main campaign battles.
These should make the campaign feel like a coordinated military effort rather than a disconnected sequence of battles.
Example: Preparation for Sable Crossing
Before confronting the Ash Marshal, the player could undertake optional operations such as:
Destroy the Siege Camp
Reduces the number of Sappers or siege enemies encountered during the main battle.
Capture the Supply Depot
Provides additional starting gold or supplies.
Rescue the Scouts
Improves intelligence regarding enemy compositions and attack directions.
Additional optional objectives throughout the campaign could involve:

* Rescuing captured allied troops.
* Disabling enemy fortifications.
* Intercepting reinforcements.
* Destroying enemy supply lines.
* Recovering magical artifacts.
* Securing alternative routes.
* Protecting settlements.
* Recovering important faction resources.

Optional operations should provide meaningful advantages without making the primary campaign impossible for players who skip them.
Completed operations should be recorded in campaign state and affect the relevant subsequent encounters.
Do not remove or undermine the existing beacon-lighting decisions, alliance progression, alternate endings, or Dawnspire finale.
16. Faction-Specific Reinforcement Abilities
Give each allied faction a unique reinforcement ability earned through its regional questline.
These abilities should be distinct from ordinary castle abilities and generally have limited uses per battle.
Engineers' Guild — Emergency Fortification
Rapidly constructs temporary defensive barriers or other appropriate emergency fortifications.
Woodland Watch — From the Shadows
Deploys a group of Assassins at a valid designated position, potentially behind enemy lines.
Sanctuary — Mercy's Intervention
Dispatches experienced Healers to assist wounded and downed allied troops.
Mining Guild — Grand Battery
Provides temporary heavy artillery support.
Northern Covenant — Winter's Wrath
Creates a temporary blizzard that primarily affects enemies.
Martial Order — Order's Vanguard
Deploys a group of elite Martial Artists.
Free Cities — Golden Company
Dispatches mercenary reinforcements using existing troop archetypes.
Mage Conclave — Arcane Convergence
Creates a powerful temporary magical nexus that assists allied spellcasters or unleashes controlled magical effects.
Reinforcement Requirements

* Use existing troop types and established faction identities.
* Do not create additional standard recruitable troop classes.
* Clearly communicate unlock requirements, activation conditions, cooldowns, and remaining uses.
* Prevent reinforcements from being deployed into invalid or inaccessible locations.
* Balance these abilities against existing castle abilities.
* Integrate them into appropriate major campaign encounters.
* Determine which summoned troops are temporary and which persist, and communicate this to the player.

17. Named Faction Champions
Allow selected existing faction leaders or established named characters to participate directly in major battles.
Champions should be unique campaign characters rather than new standard troop types.
They should use existing troop archetypes as their foundation but possess unique fixed abilities, appearances, personalities, and battlefield roles.
Example Champions
Captain Maren Hale — Ashwatch
A frontline commander who rallies Knights and Pikemen, strengthens formations, and helps stabilize defensive lines.
Dagna Coalbright — Deepdelve
An artillery and engineering specialist who improves nearby siege weapons and supports fortifications.
Mother Ilse Varrow — Mercy Vale
An exceptional support champion specializing in mass healing, protection, and emergency recovery.
Abbot Kaito Ren — The Monastery
A powerful Martial Artist capable of advanced martial techniques and inspiring nearby allies.
Review existing faction leaders and named characters to determine additional suitable champions.
Do not force characters into combat roles that contradict their established lore.
Champion Requirements

* Unique abilities rather than standard four-path upgrades.
* Limited deployment.
* Appropriate dialogue.
* Distinct visual indicators.
* Individual inspection information.
* Relevant interactions with allied troops.
* Meaningful participation in major campaign encounters.

Develop appropriate downed and retreat mechanics for champions so that an unexpected gameplay death cannot break future required story events.
Champions should make the assembled alliance at Dawnspire feel personal and connected to the player's journey.
18. Dawnspire Memorial and Hall of Remembrance
Introduce a campaign memorial that records the player's accomplishments and sacrifices.
The memorial should be accessible from an appropriate campaign interface and become part of the restored Dawnspire following the true ending.
Track:

* Soldiers permanently lost.
* Names of fallen soldiers.
* Troop types and veterancy ranks of fallen soldiers.
* Battles in which soldiers died.
* Notable battlefield accomplishments.
* Legendary soldiers lost.
* Civilians rescued.
* Allied forces saved.
* Settlements protected.
* Campaign battles won.
* Beacons lit.
* Factions united.
* Regional commanders defeated.
* Optional operations completed.

The player should be able to view particularly distinguished fallen soldiers and their service records.
Include appropriate memorial text, music, visual presentation, and references to the game's established themes.
The memorial should reinforce the central message:
"No one holds the line alone."
Connect the memorial to the existing campaign endings without replacing their established conclusions.
Phase 5 — Expanded Battle Types and Challenges
19. New Battle Types
Introduce the following five battle types while preserving all existing battle types and scripted campaign encounters.
Siege Defense
The player defends multiple successive layers of fortifications.
Core mechanics:

* Multiple defensive walls and gates.
* Secondary fallback positions.
* Progressive defensive breaches.
* Retreat orders.
* Preservation of surviving troops.
* Final defense of the keep or primary objective.

Losing an outer defensive layer should not necessarily result in defeat.
Relief Force
The player begins with a mobile army and advances toward an allied settlement under siege.
Core mechanics:

* Allied defenders fight independently before the player arrives.
* Delays result in additional allied casualties and structural damage.
* The player encounters enemy forces while advancing.
* Reaching the settlement allows surviving defenders to assist.
* The mission transitions into a coordinated defense.

Counteroffensive
Alternate between defensive and offensive phases.
Core mechanics:

* Defend an initial position.
* Survive an enemy attack.
* Advance during a temporary opening.
* Capture enemy-held positions.
* Establish new defensive lines.
* Repel enemy counterattacks.
* Gradually push toward the final objective.

This battle type should reward the use of reserves, formations, mobile troops, and advanced group orders.
Last Stand
Begin with a predetermined army and limited or nonexistent recruitment.
Core mechanics:

* Limited reinforcements.
* Restricted resources.
* Greater importance placed on healing and revival.
* Preservation of individual soldiers.
* Increasing enemy pressure.
* Survival or protection of a final objective.

Encirclement
Defend a central position against enemies approaching from multiple directions.
Core mechanics:

* Multiple simultaneous attack directions.
* Changing threat levels.
* Limited defensive coverage.
* Opportunities to deploy reserve forces.
* Increased importance of group orders and rapid repositioning.

Integrate these battle types into appropriate campaign missions, standalone battles, challenges, Expedition encounters, and custom configurations.
20. Challenge Mode
Introduce a dedicated challenge mode containing handcrafted scenarios that test different aspects of player mastery.
Initial challenges should include:
The Last Ten
Survive using no more than 10 troops.
Unbreakable
Complete the scenario without allowing any troop to become downed.
Steel and Blood
Use only eligible physical melee troops.
Arcane Supremacy
Use only eligible magical troops and abilities.
No Stone Left Standing
Complete the scenario without constructing barricades or towers.
Against the Giants
Survive waves consisting primarily of powerful elite enemies.
The Endless Hunt
Enemies primarily target the player's troops rather than ordinary objectives.
A Poor Man's War
Complete the battle with significantly reduced gold income.
United We Stand
Deploy eligible troops representing every applicable allied faction.
Hold Until Dawn
Survive continuous enemy attacks without normal preparation breaks.
Challenge System Requirements
Each challenge should have:

* A unique name.
* A clear description.
* Explicit restrictions.
* Defined victory and defeat conditions.
* Difficulty indicators.
* Completion tracking.
* Performance statistics.
* Appropriate rewards.

Challenge restrictions should be enforced through gameplay rather than relying solely on player honesty.
Rewards may include cosmetic appearances, banners, achievements, titles, medals, or additional codex entries.
Do not lock essential combat upgrades behind challenge completion.
Phase 6 — Expedition Mode and Relics
21. Expedition Mode
Introduce a roguelite-inspired Expedition mode in which the player commands a persistent army through a branching sequence of encounters.
Unlike Classic mode, where the player builds and improves an army on a single battlefield, Expedition mode should require adapting the same army to a variety of battlefields, objectives, enemy compositions, and strategic circumstances.
Starting Conditions
The player begins with:

* A small starting army.
* Limited gold.
* Basic equipment and upgrades.
* An initial region or starting location.
* A branching route toward a major objective.

Persistent Army
Between encounters, retain appropriate:

* Individual troop identities.
* Veterancy.
* Surviving troops.
* Purchased upgrades.
* Gold and resources.
* Relics.
* Relevant injuries or recovery state.

Permanent troop losses should remain meaningful throughout the expedition.
Emplacements should generally remain associated with their original battlefields rather than automatically transferring between maps. Their construction costs and any allowed salvage should follow clearly defined Expedition rules.
Encounter Types
Include a variety of nodes such as:

* Standard defensive battles.
* Elite enemy encounters.
* Ambushes.
* Escort missions.
* Rescue operations.
* Siege defenses.
* Relief operations.
* Counteroffensives.
* Encirclement battles.
* Regional bosses.
* Merchant encounters.
* Rest camps.
* Training grounds.
* Abandoned fortifications.
* Faction envoys.
* Wounded allied soldiers.
* Magical shrines.
* Relic discoveries.
* Optional high-risk encounters.

Branching Routes
Allow the player to choose between different routes with varying rewards and risks.
For example, a player might choose between:

* Fighting an elite enemy encounter to earn a powerful relic.
* Visiting a rest camp to recover wounded troops.
* Visiting a merchant to purchase upgrades.
* Rescuing allied soldiers to reinforce the army.
* Taking a safer route with fewer rewards.

Provide enough information for strategic decisions while retaining some uncertainty.
Rest Camps
Allow appropriate opportunities to:

* Heal surviving troops.
* Recruit replacements.
* Train troops.
* Purchase upgrades.
* Reorganize the army.
* Recover limited resources.

Rest camps should involve meaningful decisions rather than automatically restoring everything for free.
Expedition Difficulty
Gradually increase difficulty as the expedition progresses.
Use existing regional enemies, warbands, elite modifiers, environmental hazards, and bosses to generate variety.
Avoid impossible combinations and provide safeguards against encounters that cannot reasonably be completed with the available army.
Expedition Progression
Create appropriate long-term progression through:

* Completion records.
* Achievements.
* Cosmetic rewards.
* Difficulty levels.
* Starting army options.
* Expedition statistics.
* Personal bests.
* Discoverable codex entries.

Avoid permanent statistical advantages that eventually trivialize the mode.
Technical Requirements

* Support saving and resuming expeditions.
* Persist branching route state.
* Preserve individual troop data.
* Support seeded generation for reproducibility and testing.
* Prevent invalid encounter combinations.
* Provide clear transition screens between battles.
* Include an expedition summary following victory or defeat.
* Track fallen soldiers and notable veteran accomplishments throughout the run.

22. Relics and Artifacts
Introduce a relic system primarily intended for Expedition mode, with optional support for Classic mode through explicitly enabled modifiers.
Relics should provide meaningful strategic effects rather than simply increasing all statistics.
Initial Relics
Banner of the First Oath
The first eligible troop downed during each wave automatically revives.
Greenwood's Fang
Improves the opening attacks of Assassins.
Heart of the Mountain
Increases barricade durability.
Frozen Tear
Improves the duration or effectiveness of eligible freezing effects.
Bell of Mercy
Healing an ally grants brief protection.
Coin of the Free Cities
Increases the gold returned through eligible troop sales.
Ember of Dawnspire
Reduces appropriate castle ability cooldowns.
Broken Crown
Increases allied damage while strengthening incoming enemies.
Relic Design Requirements
Develop additional relics associated with established factions, regional history, magical traditions, and significant campaign events.
Include a mixture of:

* Offensive relics.
* Defensive relics.
* Economic relics.
* Support relics.
* Mobility relics.
* Troop-specific relics.
* Emplacement-related relics.
* High-risk, high-reward relics.
* Formation-related relics.
* Veterancy-related relics.

Relics should encourage different army compositions and strategies between expeditions.
Establish clear stacking rules, acquisition methods, rarity rules, and any inventory limitations.
Prevent infinite ability loops, unlimited gold generation, repeated automatic revivals, or other unintended interactions.
Provide a dedicated relic interface and associated codex entries.
Phase 7 — Dynamic Music, Presentation, and Final Integration
23. Dynamic Soundtrack System
Expand the existing soundtrack system so that music responds naturally to battlefield events.
Preserve the established regional musical identities.
Introduce dynamic musical states for:
Preparation
Calm regional music while the player recruits troops, constructs emplacements, and prepares formations.
Wave Beginning
Gradual introduction of percussion or additional instrumentation.
Heavy Combat
Increased intensity when significant numbers of troops and enemies are engaged.
Defensive Breach
Urgent musical changes when an important defensive position is compromised.
Boss Arrival
A distinct theme or appropriate transition when a major enemy commander arrives.
Last Stand
A desperate and heroic musical arrangement when the army or an important objective is under severe pressure.
Victory
A triumphant regional or faction-appropriate conclusion.
Defeat
A somber musical conclusion that reflects the loss.
Dynamic Audio Requirements

* Use smooth transitions rather than abruptly restarting music.
* Avoid rapid switching between musical states.
* Establish appropriate priority rules for overlapping events.
* Support layered music where practical.
* Preserve existing music settings and volume controls.
* Avoid interrupting important dialogue.
* Ensure the system does not significantly affect game performance.

If suitable music assets do not currently exist, implement the underlying audio architecture and clearly identify which additional assets are needed. Do not replace existing music with unrelated placeholder tracks.
24. Musical Identity of the Line
Introduce a recurring musical motif representing the alliance and the concept of holding the line.
Each faction should eventually possess its own instrumental interpretation of this motif.
Examples of potential instrumentation:

* Ashwatch: Military drums and brass.
* Woodland Watch: Woodwinds and natural instrumentation.
* Sanctuary: Choir and gentle strings.
* Mining Guild: Heavy percussion and low brass.
* Northern Covenant: Atmospheric strings and bells.
* Martial Order: Restrained percussion and traditional instruments appropriate to its established identity.
* Free Cities: Lively orchestral instrumentation.
* Mage Conclave: Ethereal and magical instrumentation.

During the final confrontation with the Unbound Ogre King, explore combining the musical identities of the united factions into a single powerful arrangement.
This should reinforce the narrative significance of gathering the entire alliance.
Preserve the existing finale and its established conditions.
25. Visual Feedback and Presentation
Review every new mechanic and ensure players can understand what is happening during combat.
Add appropriate visual feedback for:

* Veterancy promotions.
* Legendary passive activations.
* Formation bonuses.
* Formation disruption.
* Crosspath synergies.
* Inter-unit interactions.
* Elite enemy modifiers.
* Enemy concealment and detection.
* Beacon Tower effects.
* Runic Gateway connections and transportation.
* Regional terrain hazards.
* Champion abilities.
* Faction reinforcements.
* Relic activations.
* Boss attacks and vulnerabilities.

Visual feedback should remain readable during large battles.
Provide appropriate settings to reduce excessive effects, combat text, and other visual clutter.
Maintain consistency with the game's existing art direction and interface design.
26. Codex and Tutorial Expansion
Update the existing codex to document every new system and mechanic.
Include dedicated sections or appropriate expansions for:

* Individual troop veterancy.
* Troop service records.
* Legendary abilities.
* Formations and formation bonuses.
* Advanced orders.
* Control groups.
* Scout reports.
* Crosspath synergies.
* Inter-unit synergies.
* Beacon Tower.
* Runic Gateway.
* Specialized enemies.
* Elite modifiers.
* Regional bosses.
* Interactive terrain.
* Optional campaign operations.
* Faction reinforcements.
* Champions.
* Dawnspire memorial.
* New battle types.
* Challenge mode.
* Expedition mode.
* Relics.
* Achievements.
* Quality-of-life systems.

Where possible, generate codex information directly from existing game data so descriptions remain synchronized with actual gameplay.
Introduce mechanics gradually through campaign tutorials, contextual explanations, or appropriate interface guidance.
Do not overwhelm new players by presenting every advanced mechanic during the opening mission.
27. Balancing and Performance Review
After implementing the new systems, conduct a comprehensive review of their interactions.
Pay particular attention to:

* Individual veterancy combined with high-tier upgrades.
* Legendary abilities combined with crosspath synergies.
* Formation bonuses combined with support auras.
* Healing and revival stacking.
* Inter-unit status-effect combinations.
* Repeated chain attacks and assassinations.
* Elite enemy modifiers combined with warband bonuses.
* Gateway transportation and recovery exploits.
* Beacon Tower support stacking.
* Champion abilities combined with faction reinforcements.
* Relic stacking.
* Late-game enemy scaling.
* Gold generation and economic exploits.
* Continuous combat encounters.
* Large army performance.

Ensure that every existing troop type remains relevant and that no single upgrade combination, formation, relic, or army composition becomes universally superior.
Use the enhanced sandbox, custom wave editor, battle statistics, and repeatable tests to evaluate performance and balance.
Test representative early-game, mid-game, late-game, and extreme late-game scenarios.
28. Save Compatibility and Regression Testing
Expand the save system to support all applicable new gameplay data.
Ensure proper handling of:

* Individual troop names and veterancy.
* Lifetime troop statistics.
* Control groups.
* Saved formations.
* Advanced orders.
* Upgrade presets.
* Campaign operation completion.
* Faction ability unlocks.
* Champion state.
* Memorial records.
* Challenge completion.
* Expedition progress.
* Relics.
* Achievements.
* New emplacement configurations.
* Gateway connections.

Existing saves should receive reasonable default values for newly introduced data wherever possible.
Test that older saves do not cause crashes, missing references, invalid upgrade combinations, or broken campaign progression.
Regression-test existing features, particularly:

* All 10 troop types.
* Existing upgrade paths.
* Existing emplacements.
* Existing targeting behaviors.
* Movement and pathfinding.
* Downed troop and revival mechanics.
* Campaign progression.
* Faction alliances.
* Classic mode.
* Existing enemy warbands.
* The Ash Marshal.
* Ogre King encounters.
* Beacon-lighting decisions.
* Both campaign endings.
* The Liberation of Dawnspire.

Implementation Roadmap
Complete the expansion in the following order.
Phase 1 — Tactical Foundations

* Individual troop veterancy.
* Troop identities and statistics.
* Formation bonuses.
* Advanced troop orders.
* Control groups.
* Saved formations.
* Scout reports.
* Quality-of-life improvements.
* Battle statistics and enhanced testing tools.

Phase 2 — Army Identity

* Crosspath synergies.
* Inter-unit combat synergies.
* Beacon Tower.
* Runic Gateway.
* New emplacement upgrade paths and crosspath interactions.

Phase 3 — Living Battlefields

* Specialized enemies.
* Elite enemy modifiers.
* Regional minibosses.
* Interactive regional terrain.
* Expanded enemy compositions.

Phase 4 — Strengthening the Alliance

* Optional campaign operations.
* Faction reinforcement abilities.
* Named faction champions.
* Dawnspire memorial.
* Campaign integration.

Phase 5 — Expanded Encounters

* Siege Defense.
* Relief Force.
* Counteroffensive.
* Last Stand.
* Encirclement.
* Challenge mode.

Phase 6 — Long-Term Replayability

* Expedition mode.
* Persistent expedition armies.
* Branching encounter generation.
* Merchants and rest camps.
* Relics and artifacts.
* Expedition progression and statistics.

Phase 7 — Final Integration

* Dynamic soundtrack.
* Faction musical identities.
* Visual feedback.
* Codex expansion.
* Tutorials.
* Save compatibility.
* Balancing.
* Performance optimization.
* Comprehensive regression testing.

Final Development Expectations
Begin by auditing the existing codebase and producing a detailed implementation plan based on these requirements.
Identify dependencies between systems and establish shared architecture before implementing features that rely on it.
Create a persistent development roadmap within the project so progress can be tracked across development sessions.
Implement the features phase by phase. Do not leave features as purely visual placeholders, nonfunctional interface elements, or descriptions without corresponding gameplay functionality.
If a mechanic already exists, evaluate its current implementation and improve it rather than duplicating it.
Where a proposed feature conflicts with established game mechanics, preserve the intended gameplay purpose and adapt the implementation to the existing architecture.
Document any significant deviations from this prompt, explain why they were necessary, and identify any features that require additional assets or development decisions.
At the end of each phase, provide:

* A summary of implemented features.
* Files and systems modified.
* Testing performed.
* Known issues.
* Balancing considerations.
* Outstanding tasks.
* Codex updates.
* Requirements for the next phase.

Do not expand the standard playable troop roster beyond the existing 10 troop types.
Do not introduce standard emplacements beyond the Beacon Tower and Runic Gateway.
Do not unnecessarily redesign the Ogre King or replace the established campaign finale.
The objective of this expansion is not simply to make Hold the Line larger. It is to make every soldier, defensive position, enemy encounter, faction, battlefield decision, and victory feel more meaningful.
A player should be able to begin with a handful of inexperienced soldiers, gradually assemble a coordinated army, develop attachments to veteran troops, discover powerful combinations, adapt to increasingly sophisticated enemy tactics, and ultimately lead an experienced fighting force capable of standing against overwhelming odds.
Above all, preserve the identity of Hold the Line:
No one holds the line alone.

