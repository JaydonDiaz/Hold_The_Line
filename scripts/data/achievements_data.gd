extends RefCounted
## Achievements: what they're for and what they give. Rewards are only for show (a medal on
## the list, a title, a banner colour or a codex line), never a fighting advantage.
## "when": checked at the end of a battle ("battle"), told by an event ("event": its kind), or
## granted by Challenge mode's or an Expedition's records ("challenge": scripts/game/challenge.gd,
## scripts/expedition/expedition_view.gd).

const LIST := {
	"first_light": {"name": "First Light", "desc": "Win a campaign battle", "when": "battle", "reward": "Medal: the Ashwatch Star"},
	"beacon": {"name": "Beacon Bearer", "desc": "Light a region's beacon", "when": "battle", "reward": "Title: Beacon Bearer"},
	"united": {"name": "No One Holds It Alone", "desc": "Bring every faction into the Line", "when": "battle", "reward": "Banner: the Line's colours"},
	"wave20": {"name": "Twenty Waves", "desc": "Hold twenty waves in Classic", "when": "battle", "reward": "Medal: the Iron Wall"},
	"wave50": {"name": "The Long Night", "desc": "Hold fifty waves in Classic", "when": "battle", "reward": "Title: Unbroken"},
	"none_lost": {"name": "Nobody Left Behind", "desc": "Win a battle without losing a single soldier for good (at least five waves)", "when": "battle", "reward": "Medal: the Healer's Ribbon"},
	"legend": {"name": "Living Legend", "desc": "A soldier rises to Legendary", "when": "event", "event": "promoted", "reward": "Codex: the Roll of Legends"},
	"old_guard": {"name": "The Old Guard", "desc": "Have five Veterans (or better) on the field at once", "when": "event", "event": "promoted", "reward": "Banner: the Old Guard"},
	"held_line": {"name": "Shoulder to Shoulder", "desc": "Keep a formation held for a full minute in battle", "when": "event", "event": "formation_long", "reward": "Medal: the Shield Wall"},
	"focus": {"name": "On My Mark", "desc": "Bring down an elite foe with Focus Fire", "when": "event", "event": "focus_kill", "reward": "Title: Marshal of the Field"},
	"kingslayer": {"name": "Kingslayer", "desc": "Defeat the Ogre King", "when": "event", "event": "boss_down", "reward": "Banner: the Broken Crown"},
	"ashfall": {"name": "Ashfall", "desc": "Defeat the Ash Marshal", "when": "event", "event": "boss_down", "reward": "Medal: the Ember"},
	"chorus": {"name": "Full Chorus", "desc": "Win a battle with four or more Bards", "when": "battle", "reward": "Title: Maestro"},
	"steel": {"name": "Steel and Nerve", "desc": "Win a battle (five waves or more) with only Knights, Pikemen, Assassins and Martial Artists", "when": "battle", "reward": "Medal: the Crossed Blades"},
	"mixed": {"name": "Every Banner", "desc": "Win a battle with all ten kinds of troop on the field", "when": "battle", "reward": "Banner: the Ten"},
	"challenger": {"name": "Up to the Challenge", "desc": "Win any challenge in Challenge mode", "when": "challenge", "reward": "Medal: the Proving Mark"},
	"trials": {"name": "Master of Trials", "desc": "Win all ten challenges", "when": "challenge", "reward": "Title: Master of Trials"},
	"expedition": {"name": "There and Back Again", "desc": "Win an Expedition", "when": "challenge", "reward": "Banner: the Long Road"},
	"flawless": {"name": "Untouched", "desc": "Win a battle (five waves or more) with no troop ever downed", "when": "battle", "reward": "Medal: the Clean Shield"},
}
