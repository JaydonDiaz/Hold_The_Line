extends Node
## Sound effects and music, all made in code when the game starts: a tiny
## synthesizer (square, triangle, saw, sine and noise voices with pitch sweeps and
## decaying envelopes) renders each effect once, and chiptune loops are composed note
## by note on a background thread:
##   title     the title screen and the campaign map: a heroic march
##   story     the prologue and other cutscenes: a slow, wistful air
##   villain   the Ogre King's and his heralds' cutscenes: drums and dread
##   calm      the meadow's peaceful music, between waves (Classic, Ashwatch...)
##   mountain  the mountains' peaceful music, between waves (Stonehollow)
##   forest    Greenwood's peaceful music between waves: a woodland air   } composed when
##   river     Sable Crossing's between waves: a march by the river      } first needed
##   snow      Frostmarch's between waves: a cold, glassy air              }
##   city      the Free Cities' between waves: a market dance              }
##   calm_*    every other map's own between waves (CALMS, by the map's "music"), composed
##             when that map is first played on
##   battle    during waves on the open meadow (Classic, and battlefields without their own)
##   battle_*  during waves on each other map: its own battle piece (BATTLES, by the map's
##             "battle" style), composed when that map is first fought on (see prepare)
## Every stage track (STAGE_TRACKS: the peaceful ones and the battle) also gets a part
## for each Bard instrument, played in sync and faded in while a Bard with that
## instrument is on the field, so Bards play along with any stage's music.
## Every battle piece also gets the battle state layers (line_music.gd: the wave's drums,
## heavy combat, a boss's dread, and the last stand's Line motif in the region's people's
## arrangement), faded in and out by the music director (game/music_director.gd) through
## set_state, and the stings and victory/defeat cadences play over it (play_sting). Music and effects have their own volume (saved between games).
## Each finished piece is kept for as long as the game runs (see _cache), so the scene
## reloads between campaign battles don't compose everything again; a scene that's
## leaving stops its composer after the piece in hand instead of waiting for the rest.

const RATE := 22050
const SETTINGS := "user://settings.cfg"
const VOICES := 3          # copies of one effect that can sound at once
const MIN_GAP := 0.045     # seconds before the same effect can start again (busy fights stay listenable)

# Each effect is a list of layers, mixed together:
#   [wave, start Hz, end Hz, seconds, volume, delay, decay curve, duty / notes]
# wave: "square", "tri", "saw", "sine" or "noise" (its Hz is how fast it crackles).
# The pitch slides from start to end. A higher curve dies away faster. For squares
# the last value is the pulse width; an Array there plays those semitones in turn
# (an arpeggio) across the layer.
const SOUNDS := {
	"slash": [["noise", 9000, 2500, 0.09, 0.5, 0.0, 3.0, 0.5], ["square", 900, 300, 0.06, 0.12, 0.0, 2.0, 0.5]],
	"hit": [["noise", 4000, 700, 0.07, 0.5, 0.0, 3.0, 0.5], ["square", 220, 90, 0.06, 0.25, 0.0, 2.0, 0.5]],
	"punch": [["noise", 2500, 600, 0.06, 0.45, 0.0, 3.0, 0.5], ["sine", 170, 60, 0.08, 0.5, 0.0, 2.0, 0.5]],
	"bow": [["tri", 700, 1400, 0.05, 0.25, 0.0, 2.0, 0.5], ["noise", 6000, 4000, 0.09, 0.18, 0.0, 4.0, 0.5]],
	"magic": [["square", 600, 1200, 0.12, 0.18, 0.0, 2.0, 0.25], ["sine", 1200, 2400, 0.15, 0.18, 0.02, 2.0, 0.5]],
	"fire": [["noise", 1500, 400, 0.25, 0.4, 0.0, 1.5, 0.5], ["saw", 120, 60, 0.2, 0.15, 0.0, 2.0, 0.5]],
	"flame": [["noise", 1800, 900, 0.1, 0.18, 0.0, 2.0, 0.5]],
	"frost": [["sine", 1800, 2600, 0.12, 0.22, 0.0, 2.0, 0.5], ["tri", 2600, 3200, 0.1, 0.12, 0.03, 2.0, 0.5]],
	"ki": [["square", 300, 900, 0.12, 0.25, 0.0, 2.0, 0.5], ["noise", 3000, 3000, 0.08, 0.15, 0.0, 3.0, 0.5]],
	"beam": [["saw", 220, 110, 0.6, 0.3, 0.0, 1.0, 0.5], ["square", 440, 220, 0.6, 0.12, 0.0, 1.0, 0.5], ["noise", 2000, 1000, 0.5, 0.18, 0.0, 1.5, 0.5]],
	"cannon": [["noise", 1200, 150, 0.35, 0.65, 0.0, 2.0, 0.5], ["sine", 90, 35, 0.3, 0.7, 0.0, 2.0, 0.5]],
	"boom": [["noise", 900, 100, 0.45, 0.7, 0.0, 1.5, 0.5], ["sine", 70, 30, 0.4, 0.65, 0.0, 1.5, 0.5]],
	"toss": [["tri", 300, 520, 0.08, 0.22, 0.0, 2.0, 0.5]],
	"splash": [["noise", 3000, 800, 0.15, 0.3, 0.0, 2.0, 0.5], ["tri", 600, 300, 0.1, 0.15, 0.0, 2.0, 0.5]],
	"note": [["tri", 880, 880, 0.18, 0.28, 0.0, 1.5, 0.5], ["sine", 1760, 1760, 0.18, 0.1, 0.0, 2.0, 0.5]],
	"pluck": [["square", 660, 655, 0.22, 0.2, 0.0, 3.0, 0.25], ["tri", 1320, 1310, 0.15, 0.1, 0.0, 3.0, 0.5]],   # the herald's pipa
	"reed": [["square", 523, 523, 0.25, 0.14, 0.0, 1.0, 0.35], ["saw", 1046, 1046, 0.25, 0.05, 0.0, 1.2, 0.5]],   # the jester's mouth instrument
	"flute": [["sine", 1046, 1050, 0.3, 0.26, 0.0, 0.8, 0.5], ["noise", 6000, 6000, 0.12, 0.03, 0.0, 2.0, 0.5]],   # the nature-bard's flute
	"violin": [["saw", 880, 880, 0.35, 0.12, 0.0, 0.6, 0.5], ["square", 1760, 1760, 0.35, 0.03, 0.0, 0.8, 0.5]],   # two paths at tier 3
	"cello": [["saw", 220, 220, 0.45, 0.16, 0.0, 0.6, 0.5], ["tri", 110, 110, 0.45, 0.12, 0.0, 0.7, 0.5]],   # three paths at tier 2
	"harp": [["tri", 1046, 1046, 0.35, 0.22, 0.0, 2.0, [0, 4, 7]], ["sine", 2093, 2093, 0.3, 0.06, 0.0, 2.5, 0.5]],   # every path started
	"drum": [["sine", 200, 80, 0.18, 0.5, 0.0, 2.0, 0.5], ["noise", 3000, 3000, 0.08, 0.15, 0.0, 3.0, 0.5], ["tri", 2400, 2400, 0.12, 0.05, 0.03, 3.0, 0.5]],   # a jingling hand drum
	"zap": [["noise", 7000, 3000, 0.18, 0.3, 0.0, 2.0, 0.5], ["square", 1500, 600, 0.15, 0.15, 0.0, 2.0, 0.3]],
	"lance": [["saw", 900, 300, 0.25, 0.25, 0.0, 1.5, 0.5], ["sine", 1800, 900, 0.25, 0.18, 0.0, 1.5, 0.5]],
	"flash": [["square", 1500, 3000, 0.2, 0.18, 0.0, 1.5, 0.5], ["noise", 9000, 9000, 0.2, 0.12, 0.0, 2.0, 0.5]],
	"spell": [["sine", 784, 784, 0.3, 0.22, 0.0, 1.0, [0, 3, 7, 12]], ["tri", 1568, 1568, 0.3, 0.08, 0.0, 1.5, [0, 3, 7, 12]]],
	"heal": [["sine", 660, 660, 0.3, 0.25, 0.0, 1.0, [0, 4, 7, 12]]],
	"revive": [["tri", 523, 523, 0.5, 0.3, 0.0, 0.8, [0, 4, 7, 12, 16]], ["sine", 1046, 1046, 0.5, 0.1, 0.0, 1.0, [0, 4, 7, 12, 16]]],
	"coin": [["square", 988, 988, 0.16, 0.18, 0.0, 1.0, [0, 5]]],
	"gem": [["tri", 1319, 1319, 0.3, 0.25, 0.0, 1.0, [0, 4, 7, 12]], ["sine", 2637, 2637, 0.3, 0.08, 0.0, 1.5, [0, 4, 7, 12]]],
	"die": [["noise", 2000, 300, 0.15, 0.3, 0.0, 2.0, 0.5], ["square", 300, 80, 0.15, 0.15, 0.0, 2.0, 0.5]],
	"down": [["square", 400, 100, 0.4, 0.25, 0.0, 1.0, 0.5], ["noise", 1500, 300, 0.2, 0.2, 0.0, 2.0, 0.5]],
	"castle": [["noise", 600, 80, 0.3, 0.55, 0.0, 2.0, 0.5], ["sine", 60, 30, 0.3, 0.6, 0.0, 2.0, 0.5]],
	"upgrade": [["square", 523, 523, 0.28, 0.2, 0.0, 0.8, [0, 4, 7, 12]], ["tri", 1046, 1046, 0.28, 0.1, 0.0, 1.0, [0, 4, 7, 12]]],
	"place": [["tri", 220, 330, 0.08, 0.28, 0.0, 2.0, 0.5], ["noise", 3000, 1500, 0.05, 0.15, 0.0, 3.0, 0.5]],
	"sell": [["square", 659, 659, 0.15, 0.2, 0.0, 1.0, [7, 0]]],
	"horn": [["saw", 196, 196, 0.35, 0.22, 0.0, 0.8, 0.5], ["saw", 262, 262, 0.5, 0.22, 0.25, 0.8, 0.5], ["square", 131, 131, 0.75, 0.1, 0.0, 0.8, 0.5]],
	"fanfare": [["square", 523, 523, 0.6, 0.2, 0.0, 0.6, [0, 4, 7, 12, 7, 12]], ["tri", 262, 262, 0.6, 0.18, 0.0, 0.6, [0, 0, 7, 7, 4, 7]]],
	"victory": [["square", 523, 523, 1.2, 0.2, 0.0, 0.5, [0, 4, 7, 12, 7, 12, 16, 19]], ["tri", 131, 131, 1.2, 0.2, 0.0, 0.5, [0, 7, 5, 7, 0, 7, 12, 12]]],
	"defeat": [["square", 392, 392, 1.0, 0.2, 0.0, 0.7, [7, 3, 0, -5]], ["tri", 98, 98, 1.0, 0.2, 0.0, 0.7, [7, 3, 0, -5]]],
	"stomp": [["sine", 60, 25, 0.45, 0.85, 0.0, 1.5, 0.5], ["noise", 400, 80, 0.35, 0.45, 0.0, 1.5, 0.5]],
	"rise": [["saw", 110, 220, 0.4, 0.2, 0.0, 1.0, 0.5], ["noise", 800, 2500, 0.35, 0.12, 0.0, 1.5, 0.5]],
	"powerup": [["square", 200, 1600, 0.5, 0.2, 0.0, 0.6, 0.5], ["noise", 2000, 6000, 0.5, 0.1, 0.0, 1.0, 0.5]],
	"dash": [["noise", 5000, 1500, 0.15, 0.32, 0.0, 2.0, 0.5], ["tri", 300, 600, 0.1, 0.12, 0.0, 2.0, 0.5]],
	"freeze": [["tri", 3000, 1500, 0.15, 0.18, 0.0, 2.0, 0.5], ["noise", 8000, 8000, 0.1, 0.1, 0.0, 3.0, 0.5]],
	"rain": [["noise", 6000, 2000, 0.3, 0.28, 0.0, 1.5, 0.5], ["noise", 1500, 300, 0.25, 0.3, 0.2, 2.0, 0.5]],
	"alarm": [["tri", 784, 784, 0.9, 0.3, 0.0, 1.2, 0.5], ["sine", 1976, 1976, 0.7, 0.1, 0.0, 1.6, 0.5], ["tri", 784, 784, 0.9, 0.25, 0.35, 1.2, 0.5], ["sine", 1976, 1976, 0.7, 0.08, 0.35, 1.6, 0.5]],   # the castle's alarm bell, struck twice
	"click": [["square", 1400, 900, 0.035, 0.09, 0.0, 3.0, 0.5], ["noise", 5000, 3000, 0.025, 0.05, 0.0, 4.0, 0.5]],   # a button pressed
	"crumble": [["noise", 1200, 200, 0.25, 0.4, 0.0, 1.5, 0.5]],
}

# Bard notes and the like are pitched to a pentatonic scale so they sound musical.
const PENTATONIC := [0, 2, 4, 7, 9, 12]

var _streams := {}     # effect name -> AudioStreamWAV
var _players := {}     # effect name -> [AudioStreamPlayer]
var _next := {}        # effect name -> index of the voice to use next
var _last := {}        # effect name -> when it last started (seconds)
var _music := {}       # "calm" / "battle" -> AudioStreamWAV, once composed
var _music_players: Array[AudioStreamPlayer] = []
var _layers := []      # Bard instruments playing along with the music right now
var _stop := false     # the scene is going: the composer thread stops after its current piece
var _picked := 0       # how many pieces had been made (_made) when this player last took them up
static var _made := 0  # pieces made so far, ever (counted, as _cache also loses some: _forget_old)
static var _cache := {}             # piece -> AudioStreamWAV: "fx:<effect>", a track, "<track>:<instrument>", "ensemble"
const STAGE_TRACKS := ["calm", "mountain", "battle"]   # the music Bards play along with (and every battle_*)
# Each map's own battle music: a style for the battle composer. "bpm", "chords" (root MIDI
# note, "maj"/"min"), "seed" (the lead's turns), "lead" (its wave), "bass" ("eighths",
# "gallop", "offbeat", "pedal"), "drums" ("rock", "march", "tribal", "halftime"), "arp"
# ("pendulum", "up", "triplet", "none"), "range" (the lead's lowest and highest notes).
# Dawnspire's (the final siege) add: "motif": true (the Dawnspire hymn, DAWN_MOTIF, carries
# the lead through the first four bars of every eight), "horns" (the lead doubled an octave
# down, brassy), "choir" (the chord held under each bar), and the "war" drums (great low
# drums on the beat, a snare, rolls into each phrase, a crash at its head).
# The Dawnspire hymn: four bars, each note [16th it starts on, 16ths it lasts, the chord's
# tone (0 root, 1 third, 2 fifth), octave], so it fits whatever chord it falls on.
const DAWN_MOTIF := [
	[[0, 4, 0, 0], [4, 2, 1, 0], [6, 2, 2, 0], [8, 6, 0, 1], [14, 2, 2, 0]],
	[[0, 4, 1, 0], [4, 4, 2, 0], [8, 4, 0, 1], [12, 4, 2, 0]],
	[[0, 3, 2, 0], [3, 1, 0, 1], [4, 4, 1, 1], [8, 4, 0, 1], [12, 4, 2, 0]],
	[[0, 6, 0, 1], [6, 2, 2, 0], [8, 8, 0, 0]],
]
const BATTLES := {
	"ridge": {"bpm": 132, "chords": [[50, "min"], [46, "maj"], [48, "maj"], [45, "maj"], [50, "min"], [46, "maj"], [43, "min"], [45, "maj"],
			[46, "maj"], [48, "maj"], [50, "min"], [45, "maj"], [43, "min"], [46, "maj"], [45, "maj"], [50, "min"]],
		"seed": 11, "lead": "saw", "bass": "gallop", "drums": "march", "arp": "up", "range": [62, 81]},
	"quarry": {"bpm": 118, "chords": [[52, "min"], [53, "maj"], [52, "min"], [50, "min"], [52, "min"], [53, "maj"], [55, "maj"], [53, "maj"]],
		"seed": 23, "lead": "square", "bass": "pedal", "drums": "halftime", "arp": "pendulum", "range": [60, 76]},
	"village": {"bpm": 146, "chords": [[55, "maj"], [52, "min"], [48, "maj"], [50, "maj"], [55, "maj"], [52, "min"], [48, "maj"], [50, "maj"],
			[52, "min"], [48, "maj"], [55, "maj"], [50, "maj"], [52, "min"], [50, "maj"], [48, "maj"], [50, "maj"]],
		"seed": 37, "lead": "tri", "bass": "gallop", "drums": "rock", "arp": "triplet", "range": [66, 86]},
	"road": {"bpm": 140, "chords": [[48, "maj"], [55, "maj"], [57, "min"], [53, "maj"], [48, "maj"], [55, "maj"], [53, "maj"], [55, "maj"]],
		"seed": 41, "lead": "square", "bass": "eighths", "drums": "rock", "arp": "up", "range": [64, 84]},
	"darkwood": {"bpm": 124, "chords": [[47, "min"], [43, "maj"], [45, "maj"], [42, "min"], [47, "min"], [43, "maj"], [40, "min"], [42, "maj"]],
		"seed": 53, "lead": "tri", "bass": "offbeat", "drums": "tribal", "arp": "pendulum", "range": [59, 76]},
	"ford": {"bpm": 136, "chords": [[50, "min"], [53, "maj"], [48, "maj"], [45, "min"], [46, "maj"], [53, "maj"], [48, "maj"], [45, "maj"]],
		"seed": 67, "lead": "square", "bass": "eighths", "drums": "rock", "arp": "triplet", "range": [62, 81]},
	"fens": {"bpm": 112, "chords": [[49, "min"], [45, "maj"], [49, "min"], [44, "maj"], [42, "min"], [45, "maj"], [44, "maj"], [44, "maj"]],
		"seed": 71, "lead": "tri", "bass": "pedal", "drums": "halftime", "arp": "pendulum", "range": [61, 78]},
	"embers": {"bpm": 152, "chords": [[52, "min"], [48, "maj"], [50, "maj"], [47, "min"], [52, "min"], [48, "maj"], [45, "min"], [47, "maj"]],
		"seed": 83, "lead": "saw", "bass": "eighths", "drums": "rock", "arp": "up", "range": [64, 83]},
	"frostpass": {"bpm": 126, "chords": [[50, "min"], [48, "maj"], [46, "maj"], [45, "maj"], [50, "min"], [53, "maj"], [52, "min"], [45, "maj"]],
		"seed": 101, "lead": "tri", "bass": "gallop", "drums": "march", "arp": "up", "range": [62, 82]},
	"frostlake": {"bpm": 116, "chords": [[45, "min"], [41, "maj"], [43, "maj"], [40, "min"], [45, "min"], [48, "maj"], [47, "min"], [40, "maj"]],
		"seed": 107, "lead": "sine", "bass": "pedal", "drums": "halftime", "arp": "pendulum", "range": [64, 84]},
	"whiteout": {"bpm": 134, "chords": [[47, "min"], [43, "maj"], [45, "maj"], [42, "maj"], [47, "min"], [50, "maj"], [45, "maj"], [42, "maj"]],
		"seed": 113, "lead": "square", "bass": "offbeat", "drums": "tribal", "arp": "triplet", "range": [62, 80]},
	"steps": {"bpm": 120, "chords": [[45, "min"], [43, "maj"], [41, "maj"], [40, "maj"], [45, "min"], [48, "maj"], [43, "maj"], [40, "maj"]],
		"seed": 127, "lead": "square", "bass": "pedal", "drums": "tribal", "arp": "pendulum", "range": [60, 79]},
	"gate": {"bpm": 112, "chords": [[50, "min"], [53, "maj"], [55, "maj"], [52, "min"], [50, "min"], [48, "maj"], [46, "maj"], [45, "maj"]],
		"seed": 131, "lead": "tri", "bass": "offbeat", "drums": "halftime", "arp": "up", "range": [62, 82]},
	"spires": {"bpm": 120, "chords": [[49, "min"], [45, "maj"], [52, "maj"], [47, "maj"], [49, "min"], [42, "min"], [44, "maj"], [44, "maj"]],
		"seed": 149, "lead": "sine", "bass": "pedal", "drums": "halftime", "arp": "triplet", "range": [64, 86]},
	"relight": {"bpm": 132, "chords": [[50, "min"], [46, "maj"], [53, "maj"], [48, "maj"], [50, "min"], [55, "min"], [46, "maj"], [45, "maj"]],
		"seed": 151, "lead": "tri", "bass": "gallop", "drums": "march", "arp": "pendulum", "range": [62, 84]},
	"archive": {"bpm": 112, "chords": [[45, "min"], [48, "maj"], [43, "maj"], [50, "min"], [45, "min"], [41, "maj"], [43, "maj"], [44, "maj"]],
		"seed": 157, "lead": "sine", "bass": "offbeat", "drums": "tribal", "arp": "up", "range": [60, 82]},
	"dawn": {"bpm": 138, "chords": [[48, "maj"], [52, "min"], [53, "maj"], [55, "maj"], [48, "maj"], [45, "min"], [50, "min"], [55, "maj"]],
		"seed": 137, "lead": "saw", "bass": "gallop", "drums": "march", "arp": "triplet", "range": [64, 84]},
	"market": {"bpm": 132, "chords": [[50, "maj"], [55, "maj"], [57, "maj"], [50, "maj"], [47, "min"], [55, "maj"], [57, "maj"], [57, "maj"]],
		"seed": 139, "lead": "square", "bass": "offbeat", "drums": "rock", "arp": "up", "range": [64, 84]},
	"council": {"bpm": 116, "chords": [[48, "min"], [44, "maj"], [46, "maj"], [43, "maj"], [48, "min"], [41, "min"], [43, "maj"], [43, "maj"]],
		"seed": 149, "lead": "saw", "bass": "gallop", "drums": "march", "arp": "pendulum", "range": [60, 79]},
	# Dawnspire: the assault on the walls (a drumbeat for the ram), the fight in the bailey,
	# and the last charge at the Dawn Gate.
	"siege": {"bpm": 126, "chords": [[45, "min"], [41, "maj"], [43, "maj"], [40, "min"], [45, "min"], [48, "maj"], [43, "maj"], [44, "maj"]],
		"seed": 163, "lead": "saw", "bass": "pedal", "drums": "war", "arp": "pendulum", "range": [60, 79], "motif": true, "horns": true},
	"bailey": {"bpm": 140, "chords": [[50, "min"], [48, "maj"], [46, "maj"], [45, "maj"], [50, "min"], [53, "maj"], [48, "maj"], [45, "maj"]],
		"seed": 167, "lead": "square", "bass": "gallop", "drums": "rock", "arp": "up", "range": [62, 82], "motif": true, "horns": true},
	"dawngate": {"bpm": 148, "chords": [[52, "min"], [48, "maj"], [50, "maj"], [47, "maj"], [52, "min"], [55, "maj"], [50, "maj"], [47, "maj"]],
		"seed": 173, "lead": "saw", "bass": "gallop", "drums": "war", "arp": "triplet", "range": [64, 86], "motif": true, "horns": true, "choir": true},
	# Inside the citadel: the Gatehouse Hall (close stone, a grim march), and the Hall of
	# Banners (wider, faster, the old hymn's chords turned dark).
	"gatehall": {"bpm": 132, "chords": [[47, "min"], [43, "maj"], [45, "maj"], [42, "maj"], [47, "min"], [50, "maj"], [45, "maj"], [42, "maj"]],
		"seed": 179, "lead": "square", "bass": "pedal", "drums": "march", "arp": "pendulum", "range": [59, 79], "motif": true},
	"banners": {"bpm": 154, "chords": [[49, "min"], [45, "maj"], [47, "maj"], [44, "maj"], [49, "min"], [52, "maj"], [47, "maj"], [44, "min"]],
		"seed": 181, "lead": "saw", "bass": "gallop", "drums": "rock", "arp": "up", "range": [61, 84], "motif": true, "horns": true},
	# ...and the rest of the citadel: its cells, its stores, the defiled chapel, the deep
	# cells, the Long Gallery, the treasury.
	"cells": {"bpm": 136, "chords": [[45, "min"], [44, "maj"], [45, "min"], [41, "maj"], [45, "min"], [48, "maj"], [44, "maj"], [44, "maj"]],
		"seed": 197, "lead": "square", "bass": "pedal", "drums": "march", "arp": "none", "range": [57, 77], "motif": true},
	"stores": {"bpm": 150, "chords": [[48, "min"], [46, "maj"], [44, "maj"], [43, "maj"], [48, "min"], [51, "maj"], [46, "maj"], [43, "maj"]],
		"seed": 199, "lead": "tri", "bass": "eighths", "drums": "rock", "arp": "up", "range": [60, 82], "motif": true},
	"chapel": {"bpm": 120, "chords": [[50, "min"], [46, "maj"], [43, "min"], [45, "maj"], [50, "min"], [53, "maj"], [46, "maj"], [45, "maj"]],
		"seed": 211, "lead": "saw", "bass": "pedal", "drums": "march", "arp": "pendulum", "range": [62, 84], "motif": true, "choir": true},
	"dungeon": {"bpm": 140, "chords": [[44, "min"], [40, "maj"], [42, "maj"], [39, "min"], [44, "min"], [47, "maj"], [42, "maj"], [39, "maj"]],
		"seed": 223, "lead": "square", "bass": "gallop", "drums": "tribal", "arp": "triplet", "range": [56, 76], "motif": true},
	"gallery": {"bpm": 160, "chords": [[51, "min"], [47, "maj"], [49, "maj"], [46, "maj"], [51, "min"], [54, "maj"], [49, "maj"], [46, "maj"]],
		"seed": 227, "lead": "saw", "bass": "gallop", "drums": "war", "arp": "triplet", "range": [63, 87], "motif": true, "horns": true, "choir": true},
	# The Throne Room: the Ogre King himself.
	"throne": {"bpm": 168, "chords": [[45, "min"], [41, "maj"], [43, "maj"], [40, "maj"], [45, "min"], [48, "maj"], [41, "maj"], [44, "maj"]],
		"seed": 269, "lead": "saw", "bass": "gallop", "drums": "war", "arp": "triplet", "range": [57, 86], "motif": true, "horns": true, "choir": true},
	# The Fields of Dawn: the last battle, every people of the Line on the field.
	"dawnfield": {"bpm": 156, "chords": [[50, "maj"], [45, "maj"], [47, "min"], [43, "maj"], [50, "maj"], [52, "min"], [43, "maj"], [45, "maj"]],
		"seed": 271, "lead": "saw", "bass": "gallop", "drums": "war", "arp": "up", "range": [62, 88], "motif": true, "horns": true, "choir": true},
	"treasury": {"bpm": 146, "chords": [[46, "min"], [42, "maj"], [44, "maj"], [41, "maj"], [46, "min"], [49, "maj"], [44, "maj"], [41, "min"]],
		"seed": 229, "lead": "tri", "bass": "gallop", "drums": "march", "arp": "up", "range": [58, 80], "motif": true},
	"carnival": {"bpm": 144, "chords": [[53, "maj"], [50, "min"], [46, "maj"], [48, "maj"], [53, "maj"], [57, "min"], [46, "maj"], [48, "maj"]],
		"seed": 151, "lead": "tri", "bass": "eighths", "drums": "tribal", "arp": "triplet", "range": [65, 86]},
	"ashen": {"bpm": 128, "chords": [[54, "min"], [50, "maj"], [52, "maj"], [49, "min"], [54, "min"], [47, "min"], [49, "maj"], [49, "maj"]],
		"seed": 97, "lead": "square", "bass": "gallop", "drums": "march", "arp": "none", "range": [61, 80]},
	"greenwood": {"bpm": 128, "chords": [[52, "min"], [50, "maj"], [48, "maj"], [50, "maj"], [52, "min"], [55, "maj"], [50, "maj"], [47, "min"],
			[48, "maj"], [50, "maj"], [52, "min"], [47, "min"], [45, "min"], [48, "maj"], [50, "maj"], [52, "min"]],
		"seed": 113, "lead": "tri", "bass": "offbeat", "drums": "tribal", "arp": "triplet", "range": [64, 86]},
	"deepdelve": {"bpm": 122, "chords": [[45, "min"], [46, "maj"], [45, "min"], [43, "maj"], [41, "maj"], [43, "maj"], [44, "maj"], [45, "min"]],
		"seed": 127, "lead": "square", "bass": "pedal", "drums": "march", "arp": "pendulum", "range": [57, 76]},
	"mercy": {"bpm": 138, "chords": [[53, "maj"], [50, "min"], [46, "maj"], [48, "maj"], [53, "maj"], [50, "min"], [45, "min"], [48, "maj"],
			[46, "maj"], [48, "maj"], [50, "min"], [45, "min"], [46, "maj"], [48, "maj"], [53, "maj"], [53, "maj"]],
		"seed": 131, "lead": "square", "bass": "gallop", "drums": "rock", "arp": "up", "range": [65, 84]},
	"sable": {"bpm": 144, "chords": [[50, "min"], [48, "maj"], [46, "maj"], [45, "maj"], [50, "min"], [53, "maj"], [55, "min"], [45, "maj"],
			[46, "maj"], [45, "maj"], [50, "min"], [48, "maj"], [46, "maj"], [43, "min"], [45, "maj"], [45, "maj"]],
		"seed": 149, "lead": "saw", "bass": "gallop", "drums": "march", "arp": "up", "range": [62, 84]},
	"highpass": {"bpm": 134, "chords": [[50, "min"], [55, "maj"], [50, "min"], [48, "maj"], [50, "min"], [55, "maj"], [53, "maj"], [48, "maj"]],
		"seed": 101, "lead": "saw", "bass": "offbeat", "drums": "tribal", "arp": "up", "range": [62, 82]},
}
# Each map's own peaceful music between waves, where it hasn't a piece composed by hand
# (calm, mountain, forest, river, snow, city): a style for the calm composer, played as
# "calm_<style>". "bpm", "chords" (as BATTLES), "seed" (the tune's turns), "lead" (its wave),
# "range", "scale" ("major", "minor" or "penta": the notes the tune passes through),
# "accomp" ("ripple" harp-like rising chords, "drone", "pluck" off-beat plucked chords,
# "waltz" in three, "chimes" sparse high bells, "pads" held chords), "perc" ("none",
# "hand" soft hand drum, "tambourine", "march" soft snare, "heartbeat"), "color" (touches
# of the place: "birds", "wind", "water", "bells", "crackle", "shimmer", "frogs", "owl").
const CALMS := {
	# Ashwatch: the frontier at dawn, hopeful, a fife over a rising harp.
	"ashwatch": {"bpm": 86, "chords": [[50, "maj"], [55, "maj"], [52, "min"], [57, "maj"], [50, "maj"], [47, "min"], [55, "maj"], [57, "maj"]],
		"seed": 5, "lead": "square", "range": [66, 83], "scale": "major", "accomp": "ripple", "perc": "hand", "color": ["birds"]},
	# Deepdelve: deep under the canyon walls, water dripping, an anvil far off.
	"deepdelve": {"bpm": 70, "chords": [[45, "min"], [41, "maj"], [45, "min"], [40, "maj"], [43, "maj"], [41, "maj"], [40, "maj"], [45, "min"]],
		"seed": 17, "lead": "tri", "range": [57, 74], "scale": "minor", "accomp": "drone", "perc": "heartbeat", "color": ["water", "bells"]},
	# Mercy Vale: a lullaby over the fields, gentle and warm.
	"mercy": {"bpm": 78, "chords": [[53, "maj"], [50, "min"], [46, "maj"], [48, "maj"], [53, "maj"], [45, "min"], [46, "maj"], [48, "maj"]],
		"seed": 29, "lead": "sine", "range": [65, 84], "scale": "major", "accomp": "waltz", "perc": "none", "color": ["birds"]},
	# The Stone Lake: glass and wind over the ice.
	"lake": {"bpm": 64, "chords": [[47, "min"], [43, "maj"], [50, "maj"], [45, "maj"], [47, "min"], [52, "min"], [43, "maj"], [45, "maj"]],
		"seed": 31, "lead": "sine", "range": [66, 88], "scale": "minor", "accomp": "chimes", "perc": "none", "color": ["wind", "shimmer"]},
	# The Long Lake: a whiteout, the wind louder than the tune.
	"whiteout": {"bpm": 76, "chords": [[44, "min"], [40, "maj"], [42, "maj"], [44, "min"], [47, "maj"], [42, "maj"], [40, "maj"], [44, "min"]],
		"seed": 43, "lead": "tri", "range": [60, 79], "scale": "minor", "accomp": "pads", "perc": "none", "color": ["wind"]},
	# The Thousand Steps: a monk's bamboo flute, temple bells, the climb.
	"steps": {"bpm": 74, "chords": [[45, "min"], [43, "maj"], [41, "maj"], [43, "maj"], [45, "min"], [40, "min"], [41, "maj"], [45, "min"]],
		"seed": 47, "lead": "sine", "range": [64, 86], "scale": "penta", "accomp": "drone", "perc": "hand", "color": ["bells"]},
	# The Monastery Gate: a plucked pipa in the courtyard, a wooden drum.
	"gate": {"bpm": 92, "chords": [[50, "maj"], [47, "min"], [55, "maj"], [50, "maj"], [52, "min"], [55, "maj"], [57, "maj"], [50, "maj"]],
		"seed": 59, "lead": "tri", "range": [62, 81], "scale": "penta", "accomp": "pluck", "perc": "hand", "color": ["bells"]},
	# The Exchange: the council's stately harpsichord.
	"exchange": {"bpm": 96, "chords": [[48, "min"], [43, "maj"], [44, "maj"], [41, "min"], [48, "min"], [46, "maj"], [43, "maj"], [43, "maj"]],
		"seed": 61, "lead": "square", "range": [60, 79], "scale": "minor", "accomp": "pluck", "perc": "march", "color": []},
	# The Carnival Plaza: a lantern-lit waltz at night.
	"carnival": {"bpm": 104, "chords": [[53, "maj"], [48, "maj"], [50, "min"], [46, "maj"], [53, "maj"], [45, "min"], [46, "maj"], [48, "maj"]],
		"seed": 73, "lead": "square", "range": [65, 86], "scale": "major", "accomp": "waltz", "perc": "tambourine", "color": []},
	# The Broken Circle: the Spires' mystery, crystals humming.
	"spires": {"bpm": 68, "chords": [[49, "min"], [45, "maj"], [52, "maj"], [47, "maj"], [49, "min"], [42, "min"], [44, "maj"], [44, "maj"]],
		"seed": 79, "lead": "sine", "range": [64, 88], "scale": "minor", "accomp": "drone", "perc": "none", "color": ["shimmer"]},
	# The Three Spires: the network waking, light rising.
	"relight": {"bpm": 84, "chords": [[50, "maj"], [46, "maj"], [53, "maj"], [48, "maj"], [50, "maj"], [55, "min"], [46, "maj"], [45, "maj"]],
		"seed": 89, "lead": "tri", "range": [62, 86], "scale": "major", "accomp": "ripple", "perc": "none", "color": ["shimmer"]},
	# The Lost Archive: dust and pages, a music box in an empty hall.
	"archive": {"bpm": 72, "chords": [[45, "min"], [48, "maj"], [43, "maj"], [50, "min"], [45, "min"], [41, "maj"], [43, "maj"], [44, "maj"]],
		"seed": 97, "lead": "sine", "range": [69, 91], "scale": "minor", "accomp": "chimes", "perc": "none", "color": []},
	# The Meadow Road: a walking song.
	"road": {"bpm": 100, "chords": [[48, "maj"], [53, "maj"], [55, "maj"], [48, "maj"], [45, "min"], [53, "maj"], [55, "maj"], [55, "maj"]],
		"seed": 101, "lead": "square", "range": [64, 83], "scale": "major", "accomp": "pluck", "perc": "march", "color": ["birds"]},
	# The Darkwood: dark pines, an owl, something watching.
	"darkwood": {"bpm": 66, "chords": [[47, "min"], [43, "maj"], [45, "min"], [42, "maj"], [47, "min"], [40, "min"], [43, "maj"], [42, "maj"]],
		"seed": 103, "lead": "tri", "range": [59, 76], "scale": "minor", "accomp": "drone", "perc": "heartbeat", "color": ["owl"]},
	# The Village Fields: a country dance.
	"village": {"bpm": 112, "chords": [[55, "maj"], [50, "maj"], [52, "min"], [48, "maj"], [55, "maj"], [50, "maj"], [48, "maj"], [50, "maj"]],
		"seed": 107, "lead": "square", "range": [67, 86], "scale": "major", "accomp": "waltz", "perc": "tambourine", "color": ["birds"]},
	# The High Pass: open fifths and thin air.
	"highpass": {"bpm": 80, "chords": [[50, "min"], [48, "maj"], [50, "min"], [55, "maj"], [50, "min"], [53, "maj"], [48, "maj"], [50, "min"]],
		"seed": 109, "lead": "saw", "range": [62, 81], "scale": "penta", "accomp": "pads", "perc": "none", "color": ["wind"]},
	# The Old Ford: the river running over stones.
	"ford": {"bpm": 90, "chords": [[52, "maj"], [49, "min"], [45, "maj"], [47, "maj"], [52, "maj"], [45, "maj"], [47, "maj"], [47, "maj"]],
		"seed": 113, "lead": "tri", "range": [64, 83], "scale": "major", "accomp": "ripple", "perc": "none", "color": ["water", "birds"]},
	# The Fens: mist, frogs, the road picking its way.
	"fens": {"bpm": 72, "chords": [[49, "min"], [45, "maj"], [49, "min"], [44, "maj"], [42, "min"], [45, "maj"], [44, "maj"], [44, "maj"]],
		"seed": 127, "lead": "sine", "range": [61, 78], "scale": "minor", "accomp": "pads", "perc": "none", "color": ["frogs", "water"]},
	# Dawnspire's Approach: war drums far off under the walls, the wind over burnt fields.
	"dsapproach": {"bpm": 70, "chords": [[45, "min"], [41, "maj"], [43, "maj"], [40, "min"], [45, "min"], [48, "maj"], [43, "maj"], [44, "maj"]],
		"seed": 137, "lead": "saw", "range": [57, 76], "scale": "minor", "accomp": "drone", "perc": "heartbeat", "color": ["wind", "crackle"]},
	# The Outer Bailey: a ruined ward, a bell tolling somewhere inside.
	"bailey": {"bpm": 78, "chords": [[50, "min"], [46, "maj"], [48, "maj"], [45, "maj"], [50, "min"], [53, "maj"], [48, "maj"], [45, "maj"]],
		"seed": 139, "lead": "tri", "range": [60, 79], "scale": "minor", "accomp": "pads", "perc": "march", "color": ["bells"]},
	# The Dawn Gate: the old Line's hymn, coming back as the army reaches the citadel.
	"dawngate": {"bpm": 76, "chords": [[52, "maj"], [47, "maj"], [49, "min"], [45, "maj"], [52, "maj"], [54, "min"], [45, "maj"], [47, "maj"]],
		"seed": 149, "lead": "sine", "range": [64, 86], "scale": "major", "accomp": "pads", "perc": "none", "color": ["shimmer", "wind"]},
	# The Gatehouse Hall: stone all round, the braziers crackling, a slow pulse.
	"gatehall": {"bpm": 64, "chords": [[47, "min"], [43, "maj"], [45, "min"], [42, "maj"], [47, "min"], [40, "maj"], [43, "maj"], [42, "maj"]],
		"seed": 191, "lead": "tri", "range": [57, 76], "scale": "minor", "accomp": "drone", "perc": "heartbeat", "color": ["crackle"]},
	# The Hall of Banners: the Line's torn banners, a bell far off in the keep.
	"banners": {"bpm": 70, "chords": [[49, "min"], [45, "maj"], [47, "maj"], [44, "min"], [49, "min"], [52, "maj"], [45, "maj"], [44, "maj"]],
		"seed": 193, "lead": "sine", "range": [61, 81], "scale": "minor", "accomp": "pads", "perc": "none", "color": ["bells"]},
	# The Guardroom Cells: chains, a drip, a slow heavy pulse.
	"cells": {"bpm": 58, "chords": [[45, "min"], [41, "maj"], [44, "maj"], [45, "min"], [43, "maj"], [41, "maj"], [40, "maj"], [44, "maj"]],
		"seed": 233, "lead": "tri", "range": [55, 74], "scale": "minor", "accomp": "drone", "perc": "heartbeat", "color": ["water"]},
	# The Quartermaster's Store: rummaging quiet, a plucked tune.
	"stores": {"bpm": 84, "chords": [[48, "min"], [44, "maj"], [46, "maj"], [43, "maj"], [48, "min"], [51, "maj"], [46, "maj"], [43, "maj"]],
		"seed": 239, "lead": "tri", "range": [60, 79], "scale": "minor", "accomp": "pluck", "perc": "hand", "color": []},
	# The Chapel of the Dawn: the Line's hymn on an organ-like drone, broken off.
	"chapel": {"bpm": 60, "chords": [[50, "maj"], [45, "maj"], [47, "min"], [43, "maj"], [50, "maj"], [52, "min"], [43, "maj"], [45, "maj"]],
		"seed": 241, "lead": "sine", "range": [62, 84], "scale": "major", "accomp": "drone", "perc": "none", "color": ["shimmer", "bells"]},
	# The Deep Cells: deeper, darker water dripping.
	"dungeon": {"bpm": 54, "chords": [[44, "min"], [40, "maj"], [43, "maj"], [44, "min"], [42, "maj"], [40, "maj"], [39, "maj"], [43, "maj"]],
		"seed": 251, "lead": "tri", "range": [53, 72], "scale": "minor", "accomp": "drone", "perc": "heartbeat", "color": ["water", "wind"]},
	# The Long Gallery: the old heroes in stone, a hush before the throne.
	"gallery": {"bpm": 68, "chords": [[51, "min"], [47, "maj"], [49, "maj"], [46, "min"], [51, "min"], [54, "maj"], [49, "maj"], [46, "maj"]],
		"seed": 257, "lead": "sine", "range": [63, 84], "scale": "minor", "accomp": "pads", "perc": "march", "color": ["wind"]},
	# The Throne Room: the hall gone quiet, his breathing in it.
	"throne": {"bpm": 56, "chords": [[45, "min"], [41, "maj"], [44, "maj"], [45, "min"], [43, "maj"], [41, "maj"], [40, "maj"], [44, "maj"]],
		"seed": 277, "lead": "tri", "range": [52, 74], "scale": "minor", "accomp": "drone", "perc": "heartbeat", "color": ["crackle"]},
	# The Fields of Dawn: morning over the field, the Line's hymn whole again.
	"dawnfield": {"bpm": 74, "chords": [[50, "maj"], [45, "maj"], [47, "min"], [43, "maj"], [50, "maj"], [52, "min"], [43, "maj"], [45, "maj"]],
		"seed": 281, "lead": "sine", "range": [62, 86], "scale": "major", "accomp": "pads", "perc": "march", "color": ["wind", "bells", "shimmer"]},
	# The Treasury: gold glinting in the dark.
	"treasury": {"bpm": 72, "chords": [[46, "min"], [42, "maj"], [44, "maj"], [41, "maj"], [46, "min"], [49, "maj"], [44, "maj"], [41, "maj"]],
		"seed": 263, "lead": "sine", "range": [58, 80], "scale": "minor", "accomp": "chimes", "perc": "none", "color": ["shimmer", "crackle"]},
	# The Burnt Village: a lament over the embers.
	"embers": {"bpm": 62, "chords": [[52, "min"], [48, "maj"], [45, "min"], [47, "maj"], [52, "min"], [50, "maj"], [48, "maj"], [47, "maj"]],
		"seed": 131, "lead": "tri", "range": [59, 79], "scale": "minor", "accomp": "pads", "perc": "none", "color": ["crackle"]},
	# Ashen Ridge: grey rock and ash on the wind, the ore cart creaking.
	"ashen": {"bpm": 82, "chords": [[54, "min"], [50, "maj"], [52, "maj"], [49, "min"], [54, "min"], [47, "min"], [49, "maj"], [49, "maj"]],
		"seed": 137, "lead": "square", "range": [61, 80], "scale": "minor", "accomp": "pluck", "perc": "heartbeat", "color": ["wind"]},
}
const SCENE_TRACKS := ["title", "map", "story", "villain"]    # the rest (menus, the campaign map, cutscenes)
static var _cache_lock := Mutex.new()
static var _wanted_first: Array = []   # pieces to make before anything else (a map's battle music, asked for by prepare)
const INSTRUMENTS := ["note", "pluck", "reed", "flute", "drum", "violin", "cello", "harp"]   # lute, pipa, mouth instrument, flute, hand drum, and the special three
const LAYER_OFF := -60.0
const LineMusic = preload("res://scripts/audio/line_music.gd")
const STATE_LAYERS := LineMusic.STATE_LAYERS   # battle state layers over every battle piece (line_music.gd)
var _state := {}       # state layer -> its level now (0-1; see set_state)
var _sting: AudioStreamPlayer   # stings and cadences, on the music bus
var _playing_track := ""
var _wanted_track := ""
var _thread: Thread
var music_volume := 0.6
var sfx_volume := 0.8


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # music carries on (and sliders work) while paused
	for bus in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	_load_settings()
	for sound_name in SOUNDS:
		var voices := []
		for i in VOICES:
			var p := AudioStreamPlayer.new()
			p.bus = "SFX"
			# Mixed by the engine, as on the desktop: a web build otherwise hands short
			# sounds to the browser as "samples", which skips the SFX bus made here (and
			# the effects made in code), and they never play.
			p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
			add_child(p)
			voices.append(p)
		_players[sound_name] = voices
		_next[sound_name] = 0
		_last[sound_name] = -1.0
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = "Music"
		m.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		m.volume_db = -80.0
		add_child(m)
		_music_players.append(m)
	_sting = AudioStreamPlayer.new()
	_sting.bus = "Music"
	_sting.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(_sting)
	# Making the sounds and composing the music takes a few seconds, so it's done off
	# the main thread (once per run of the game: later scenes reuse the pieces); effects
	# are ready first, and play() skips any that aren't yet.
	_pick_up()
	if not _all_made():
		_start_composer()


## Starts the composer thread, if this build can run one. A web build without thread
## support can't (nothing would ever be composed): it makes the effects on the main
## thread instead, a few a frame (each takes a few milliseconds; the music, seconds a
## piece, is left out there).
func _start_composer() -> void:
	if not _threads_ok():
		_main_thread_effects = true
		return
	_thread = Thread.new()
	if _thread.start(_compose_all) != OK:
		_main_thread_effects = true


static func _threads_ok() -> bool:
	if OS.has_environment("HTL_NO_THREADS"):
		return false   # (to try the web's fallback on the desktop)
	return not OS.has_feature("web") or OS.has_feature("threads")


var _main_thread_effects := false
const EFFECTS_BUDGET_MS := 8.0   # main-thread effects: at most this much of a frame on them


## The fallback: effects made on the main thread, as many as fit in a few milliseconds.
func _make_effects_here() -> void:
	var start := Time.get_ticks_msec()
	for sound_name in SOUNDS:
		if Time.get_ticks_msec() - start > EFFECTS_BUDGET_MS:
			return
		_cache_lock.lock()
		var have := _cache.has("fx:" + sound_name)
		_cache_lock.unlock()
		if have:
			continue
		var made: AudioStreamWAV = _render_effect(SOUNDS[sound_name])
		_cache_lock.lock()
		_cache["fx:" + sound_name] = made
		_made += 1
		_cache_lock.unlock()
	_main_thread_effects = false   # (all made)


func _exit_tree() -> void:
	_stop = true
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()
	# Stop everything so no sound is left playing as the game closes.
	for p in get_children():
		if p is AudioStreamPlayer:
			p.stop()
			p.stream = null
	_streams.clear()
	_music.clear()


## Plays an effect. pitch shifts it (1 = as made); every play is nudged a little
## so repeats don't sound identical.
func play(sound_name: String, pitch := 1.0, volume_db := 0.0) -> void:
	if not _streams.has(sound_name) or sfx_volume <= 0.0:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last[sound_name] < MIN_GAP:
		return
	_last[sound_name] = now
	var voices: Array = _players[sound_name]
	var p: AudioStreamPlayer = voices[_next[sound_name]]
	_next[sound_name] = (_next[sound_name] + 1) % voices.size()
	p.pitch_scale = pitch * randf_range(0.95, 1.05)
	p.volume_db = volume_db
	p.play()


## A note from the pentatonic scale (for Bard notes and other musical bits).
func play_note(sound_name: String, base := 1.0) -> void:
	play(sound_name, base * pow(2.0, PENTATONIC.pick_random() / 12.0))


## Which music should be playing: a track name (see the top), "ensemble", or "" for
## none. Fades between them.
func set_track(track: String) -> void:
	_wanted_track = track


const ON_DEMAND_CALM := ["forest", "river", "snow", "city"]   # stage tracks made only once a map needs them


## Whether `track` is made when it's first needed (prepare) rather than at startup.
static func on_demand(track: String) -> bool:
	return (track.begins_with("battle_") and BATTLES.has(track.substr(7))) or track in ON_DEMAND_CALM \
			or (track.begins_with("calm_") and CALMS.has(track.substr(5)))


## The battle music for map `m` (maps.gd): its own piece, or the meadow's.
static func battle_for(m: Dictionary) -> String:
	return "battle_" + m["battle"] if BATTLES.has(m.get("battle", "")) else "battle"


## Maps' own pieces kept at once: this map's peaceful and battle music, and one more (the
## next stretch's, or the last map's). Each is 15-25 MB with its parts, so a session that
## visits many maps would otherwise grow until a phone's browser closes the page.
const KEEP_MAPS := 3
static var _recent: Array = []   # the on-demand tracks asked for last, newest first


## Drops the maps' pieces no longer wanted (made again if their map comes round again).
func _forget_old() -> void:
	var keep := _recent + [_playing_track, _wanted_track]
	_cache_lock.lock()
	for piece in _cache.keys():
		var track: String = piece.get_slice(":", 0)
		if on_demand(track) and not track in keep:
			_cache.erase(piece)
	_wanted_first = _wanted_first.filter(func(p):
		var track: String = p.get_slice(":", 0)
		return not on_demand(track) or track in keep)
	_cache_lock.unlock()
	for track in _music.keys():
		if on_demand(track) and not track in keep:
			for m in _music_players:
				if not m.playing and m.stream == _music[track]:
					m.stream = null   # (a player that's done with it would hold on to it)
			_music.erase(track)


## Gets `track` (a map's battle music) composed next, with its Bard parts, if it isn't yet.
func prepare(track: String) -> void:
	if not on_demand(track):
		return
	_recent.erase(track)
	_recent.push_front(track)
	_recent.resize(mini(_recent.size(), KEEP_MAPS))
	_forget_old()
	_cache_lock.lock()
	var missing := not _cache.has(track)
	var fac := LineMusic.faction_of(track)
	for piece in [track] + _parts_of(track).map(func(i): return track + ":" + i) + ["cadence:%s:win" % fac, "cadence:%s:lose" % fac]:
		if not _cache.has(piece) and not _wanted_first.has(piece):
			_wanted_first.append(piece)
			missing = true
	_cache_lock.unlock()
	if missing and _threads_ok() and (_thread == null or not _thread.is_alive()):
		if _thread != null and _thread.is_started():
			_thread.wait_to_finish()
		_thread = Thread.new()
		_thread.start(_compose_all)


func _process(_delta: float) -> void:
	if _main_thread_effects:
		_make_effects_here()
	_pick_up()
	var want := _wanted_track
	if on_demand(want) and not _music.has(want):
		# Its own piece is still being composed: what's playing goes on till it's ready (the
		# last room's battle music into the next's). Only with nothing playing yet, the usual one.
		if _playing_track != "":
			return
		want = "battle" if want.begins_with("battle") else "calm"
	if want == _playing_track:
		return
	if want != "" and not _music.has(want):
		return   # still being composed
	_playing_track = want
	var out: AudioStreamPlayer = _music_players[0]
	var into: AudioStreamPlayer = _music_players[1]
	_music_players.reverse()
	if not out.playing and _playing_track == "":
		return   # nothing to fade out or in
	var fade := create_tween().set_parallel(true)
	if out.playing:
		fade.tween_property(out, "volume_db", -60.0, 1.2)
		fade.chain().tween_callback(out.stop)
	if _playing_track != "":
		into.stream = _music[_playing_track]
		into.volume_db = -40.0
		into.play()
		fade.tween_property(into, "volume_db", 0.0, 1.2)


func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	_apply_volumes()
	_save_settings()


func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	_apply_volumes()
	_save_settings()


func _apply_volumes() -> void:
	for pair in [["Music", music_volume], ["SFX", sfx_volume]]:
		var i := AudioServer.get_bus_index(pair[0])
		AudioServer.set_bus_mute(i, pair[1] <= 0.0)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(pair[1], 0.001)))


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		music_volume = cfg.get_value("audio", "music", music_volume)
		sfx_volume = cfg.get_value("audio", "sfx", sfx_volume)
	_apply_volumes()


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.save(SETTINGS)


# --- Synthesis -------------------------------------------------------------------

func _render_effect(layers: Array) -> AudioStreamWAV:
	var length := 0.0
	for l in layers:
		length = maxf(length, l[5] + l[3])
	var buf := PackedFloat32Array()
	buf.resize(int(length * RATE) + 1)
	for l in layers:
		var notes = l[7] if l[7] is Array else []
		var duty: float = l[7] if not (l[7] is Array) else 0.5
		_voice(buf, int(l[5] * RATE), l[3], l[1], l[2], l[0], l[4], l[6], duty, notes)
	return _to_stream(buf, false)


## Adds one voice into buf starting at sample `at`: the pitch sliding from f0 to f1
## (or stepping through `notes`, in semitones), fading in quickly and dying away.
static func _voice(buf: PackedFloat32Array, at: int, dur: float, f0: float, f1: float, wave: String,
		vol: float, curve: float, duty := 0.5, notes := [], rng_seed := 0) -> void:
	var n := int(dur * RATE)
	var attack := maxi(1, int(0.004 * RATE))
	var phase := 0.0
	var held := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed if rng_seed != 0 else 12345 + int(f0)
	var steps: int = notes.size()
	for i in n:
		var t := float(i) / n
		var f := f0 * pow(f1 / f0, t)
		var env := pow(1.0 - t, curve)
		if steps > 0:
			var k := mini(int(t * steps), steps - 1)
			f = f0 * pow(2.0, notes[k] / 12.0)
			var local := t * steps - k
			env = pow(1.0 - local, curve * 0.6) * (1.0 - 0.3 * t)
		env *= minf(1.0, float(i) / attack)
		phase += f / RATE
		var wrapped := phase >= 1.0
		phase -= floorf(phase)
		var v := 0.0
		match wave:
			"square":
				v = 1.0 if phase < duty else -1.0
			"tri":
				v = 4.0 * absf(phase - 0.5) - 1.0
			"saw":
				v = 2.0 * phase - 1.0
			"sine":
				v = sin(TAU * phase)
			"noise":
				if wrapped or i == 0:
					held = rng.randf_range(-1.0, 1.0)
				v = held
		var j := at + i
		if j < buf.size():
			buf[j] += v * vol * env


## Float samples to a 16-bit sound, gently limited so loud mixes don't clip harshly.
static func _to_stream(buf: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		var x := buf[i]
		x = x / (1.0 + absf(x) * 0.35)
		bytes.encode_s16(i * 2, int(clampf(x, -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = bytes
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = buf.size()
	return s


# --- Music -------------------------------------------------------------------------

static func _hz(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)


## Every piece, in the order they're made: the effects, both tracks (so the music can
## start), then the Bard parts, and the ensemble.
static func _pieces() -> Array:
	var out := []
	for sound_name in SOUNDS:
		out.append("fx:" + sound_name)
	# The title music first (it's what plays as the game opens), then the prologue's.
	out.append_array(["title", "story", "calm", "battle", "villain", "mountain", "map"])
	for track in STAGE_TRACKS:
		for instrument in _parts_of(track):
			out.append(track + ":" + instrument)
	out.append("ensemble")
	# The stings, and the meadow's (Ashwatch's) victory and defeat; other peoples' cadences
	# come with their battle music (prepare).
	for sting in LineMusic.STINGS:
		out.append("sting:" + sting)
	out.append_array(["cadence:ashwatch:win", "cadence:ashwatch:lose"])
	return out


## Whether every piece made at startup is there (maps' own pieces don't count).
static func _all_made() -> bool:
	_cache_lock.lock()
	var all := _pieces().all(func(p): return _cache.has(p))
	_cache_lock.unlock()
	return all


static func _piece_count() -> int:
	return _pieces().size()


## The parts that play along with a track, in order after it: the Bard instruments, and for
## a battle piece the battle state layers.
static func _parts_of(track: String) -> Array:
	if track.begins_with("battle"):
		return INSTRUMENTS + STATE_LAYERS
	return INSTRUMENTS


## The composer thread: makes each piece not already cached, and caches it.
func _compose_all() -> void:
	var queue := _pieces()
	while true:
		if _stop:
			return
		# A battle piece asked for (the map about to be fought on) goes first.
		_cache_lock.lock()
		var piece := ""
		while not _wanted_first.is_empty() and piece == "":
			var w: String = _wanted_first.pop_front()
			if not _cache.has(w):
				piece = w
		_cache_lock.unlock()
		if piece == "":
			while not queue.is_empty() and piece == "":
				var q: String = queue.pop_front()
				_cache_lock.lock()
				var done := _cache.has(q)
				_cache_lock.unlock()
				if not done:
					piece = q
		if piece == "":
			return   # everything's made
		var made: AudioStreamWAV
		if piece.begins_with("fx:"):
			made = _render_effect(SOUNDS[piece.substr(3)])
		elif piece == "calm":
			made = _compose_calm()
		elif piece == "battle":
			made = _compose_battle()
		elif piece.begins_with("battle_") and not ":" in piece:
			made = _compose_battle_style(piece.substr(7))
		elif piece.begins_with("calm_") and not ":" in piece:
			made = _compose_calm_style(piece.substr(5))
		elif piece == "forest":
			made = _compose_forest()
		elif piece == "river":
			made = _compose_river()
		elif piece == "snow":
			made = _compose_snow()
		elif piece == "city":
			made = _compose_city()
		elif piece == "title":
			made = _compose_title()
		elif piece == "story":
			made = _compose_story()
		elif piece == "villain":
			made = _compose_villain()
		elif piece == "mountain":
			made = _compose_mountain()
		elif piece == "map":
			made = _compose_map()
		elif piece == "ensemble":
			made = _compose_ensemble()
		elif piece.begins_with("sting:"):
			made = _to_stream(LineMusic.compose_sting(piece.substr(6)), false)
		elif piece.begins_with("cadence:"):
			made = _to_stream(LineMusic.compose_cadence(piece.get_slice(":", 1), piece.get_slice(":", 2) == "win"), false)
		elif piece.get_slice(":", 1) in STATE_LAYERS:
			var track := piece.get_slice(":", 0)
			made = _to_stream(LineMusic.compose_layer(track, piece.get_slice(":", 1), _track_info(track)), true)
		else:
			made = _compose_part(piece.get_slice(":", 0), piece.get_slice(":", 1))
		_cache_lock.lock()
		_cache[piece] = made
		_made += 1
		_cache_lock.unlock()


## Takes up the pieces cached so far: effects as they come, each track plain at first
## and swapped for its full version (in place, without a skip) once all its parts are in.
func _pick_up() -> void:
	if _made == _picked and _picked > 0:
		return   # (nothing new)
	_cache_lock.lock()
	_picked = _made
	var cache := _cache.duplicate()
	_cache_lock.unlock()
	var effects := {}
	for sound_name in SOUNDS:
		if not _streams.has(sound_name) and cache.has("fx:" + sound_name):
			effects[sound_name] = cache["fx:" + sound_name]
	if not effects.is_empty():
		_effects_ready(effects)
	var battles := ON_DEMAND_CALM.duplicate()
	for style in BATTLES:
		battles.append("battle_" + style)
	for style in CALMS:
		battles.append("calm_" + style)
	for track in STAGE_TRACKS + battles + SCENE_TRACKS:
		if not cache.has(track):
			continue
		var parts := [cache[track]]
		var with_parts: bool = track in STAGE_TRACKS or on_demand(track)
		if with_parts:
			for instrument in _parts_of(track):
				if cache.has(track + ":" + instrument):
					parts.append(cache[track + ":" + instrument])
		var full := parts.size() == (_parts_of(track).size() + 1 if with_parts else 1)
		var shown: int = (_music[track] as AudioStreamSynchronized).stream_count if _music.has(track) else 0
		if shown == 0 or (full and shown < parts.size()):
			_music_ready({track: parts if full else [parts[0]]})
	if cache.has("ensemble") and not _music.has("ensemble"):
		_music_ready({"ensemble": [cache["ensemble"]]})
	for piece in cache:
		if (piece.begins_with("sting:") or piece.begins_with("cadence:")) and not _stings.has(piece):
			_stings[piece] = cache[piece]


func _effects_ready(effects: Dictionary) -> void:
	for sound_name in effects:
		for p in _players[sound_name]:
			p.stream = effects[sound_name]
		_streams[sound_name] = effects[sound_name]


func _music_ready(tracks: Dictionary) -> void:
	for track in tracks:
		var parts: Array = tracks[track]
		var sync := AudioStreamSynchronized.new()
		sync.stream_count = parts.size()
		for i in parts.size():
			sync.set_sync_stream(i, parts[i])
			sync.set_sync_stream_volume(i, _part_volume(i))
		# Already playing the plain version? Carry on from the same spot with the parts in.
		for m in _music_players:
			if m.playing and _music.has(track) and m.stream == _music[track]:
				var at := m.get_playback_position()
				m.stream = sync
				m.play(at)
		_music[track] = sync


## Which Bard instruments are on the field (by their note sound names): each one adds
## its part to the music, once, however many Bards play it.
func set_layers(instruments: Array) -> void:
	instruments = instruments.duplicate()
	instruments.sort()
	if instruments == _layers:
		return
	_layers = instruments
	for track in _music:
		var sync: AudioStreamSynchronized = _music[track]
		for i in mini(INSTRUMENTS.size(), sync.stream_count - 1):   # the plain version has no parts yet
			var to := 0.0 if INSTRUMENTS[i] in _layers else LAYER_OFF
			var from := sync.get_sync_stream_volume(i + 1)
			if not is_equal_approx(from, to):
				var idx := i + 1
				create_tween().tween_method(func(v): sync.set_sync_stream_volume(idx, v), from, to, 1.0)


## Part `i` of a track's synchronized stream (0 the piece itself): how loud it is now.
func _part_volume(i: int) -> float:
	if i == 0:
		return 0.0
	if i - 1 < INSTRUMENTS.size():
		return 0.0 if INSTRUMENTS[i - 1] in _layers else LAYER_OFF
	return _level_db(float(_state.get(STATE_LAYERS[i - 1 - INSTRUMENTS.size()], 0.0)))


static func _level_db(level: float) -> float:
	return LAYER_OFF if level <= 0.01 else linear_to_db(level)


## The battle state layers' levels (layer -> 0-1, see STATE_LAYERS; a layer left out is
## off), faded to over `fade` seconds on every battle piece (the music director's call).
func set_state(levels: Dictionary, fade := 2.5) -> void:
	var changed := false
	for layer in STATE_LAYERS:
		var to := float(levels.get(layer, 0.0))
		if not is_equal_approx(to, float(_state.get(layer, 0.0))):
			changed = true
		_state[layer] = to
	if not changed:
		return
	for track in _music:
		var sync: AudioStreamSynchronized = _music[track]
		if sync.stream_count < _parts_of(track).size() + 1 or not track.begins_with("battle"):
			continue   # (the plain version: no layers yet)
		for k in STATE_LAYERS.size():
			var idx := 1 + INSTRUMENTS.size() + k
			var from := sync.get_sync_stream_volume(idx)
			var to_db := _part_volume(idx)
			if not is_equal_approx(from, to_db):
				create_tween().tween_method(func(v): sync.set_sync_stream_volume(idx, v), from, to_db, fade)


var _stings := {}      # "sting:<name>" / "cadence:<people>:win|lose" -> its stream, once made
var _duck: Tween


## Whether sting or cadence `piece` is ready to play.
func has_sting(piece: String) -> bool:
	return _stings.has(piece)


## Plays a sting or cadence on the music bus, the music ducked under it. False if it isn't
## made yet (or the music is off), so the caller can fall back on a sound effect.
func play_sting(piece: String, duck_db := -9.0) -> bool:
	if not _stings.has(piece) or music_volume <= 0.0:
		return false
	_sting.stream = _stings[piece]
	_sting.play()
	var player: AudioStreamPlayer = _music_players[0]   # (the one playing: _process swaps them)
	if player.playing and duck_db < 0.0:
		if _duck != null and _duck.is_valid():
			_duck.kill()
		var length: float = (_stings[piece] as AudioStreamWAV).get_length()
		_duck = create_tween()
		_duck.tween_property(player, "volume_db", duck_db, 0.25)
		_duck.tween_interval(maxf(0.1, length - 0.8))
		_duck.tween_property(player, "volume_db", 0.0, 1.0)
	return true


## Tempo (a sixteenth's length) and chords (root MIDI note, chord tones) of a track.
static func _track_info(track: String) -> Dictionary:
	var maj := [0, 4, 7]
	var mn := [0, 3, 7]
	match track:
		"title":
			return {"step": 60.0 / 104.0 / 4.0, "chords": [[50, maj], [45, maj], [47, mn], [43, maj], [50, maj], [45, maj], [43, maj], [45, maj],
					[47, mn], [43, maj], [50, maj], [45, maj], [43, maj], [45, maj], [50, maj], [50, maj]]}
		"story":
			return {"step": 60.0 / 72.0 / 4.0, "chords": [[45, mn], [41, maj], [48, maj], [43, maj], [45, mn], [41, maj], [48, maj], [40, maj],
					[41, maj], [43, maj], [40, mn], [45, mn], [38, mn], [41, maj], [40, maj], [45, mn]]}
		"villain":
			return {"step": 60.0 / 66.0 / 4.0, "chords": [[38, mn], [39, maj], [38, mn], [36, maj], [34, maj], [39, maj], [33, maj], [33, maj]]}
		"map":
			return {"step": 60.0 / 96.0 / 4.0, "chords": [[41, maj], [46, maj], [43, mn], [48, maj], [41, maj], [45, mn], [46, maj], [48, maj],
					[38, mn], [46, maj], [41, maj], [48, maj], [38, mn], [43, mn], [48, maj], [41, maj]]}
		"forest":
			return {"step": 60.0 / 88.0 / 4.0, "chords": [[52, mn], [50, maj], [48, maj], [50, maj], [52, mn], [47, mn], [48, maj], [50, maj],
					[45, mn], [48, maj], [50, maj], [52, mn], [45, mn], [47, mn], [48, maj], [52, mn]]}
		"river":
			return {"step": 60.0 / 112.0 / 4.0, "chords": [[50, maj], [55, maj], [57, maj], [50, maj], [47, mn], [55, maj], [57, maj], [57, maj],
					[50, maj], [55, maj], [52, mn], [57, maj], [55, maj], [57, maj], [50, maj], [50, maj]]}
		"mountain":
			return {"step": 60.0 / 92.0 / 4.0, "chords": [[43, maj], [41, maj], [48, maj], [43, maj], [43, maj], [41, maj], [45, mn], [50, maj]]}
		"snow":
			return {"step": 60.0 / 70.0 / 4.0, "chords": [[50, mn], [46, maj], [41, maj], [45, mn], [50, mn], [46, maj], [43, mn], [45, maj],
					[46, maj], [41, maj], [48, maj], [45, mn], [43, mn], [46, maj], [45, maj], [50, mn]]}
		"city":
			return {"step": 60.0 / 120.0 / 4.0, "chords": [[55, maj], [48, maj], [50, maj], [55, maj], [52, mn], [48, maj], [50, maj], [50, maj],
					[55, maj], [52, mn], [48, maj], [50, maj], [47, mn], [48, maj], [50, maj], [55, maj]]}
	if track.begins_with("calm_"):
		var cs: Dictionary = CALMS[track.substr(5)]
		var cch: Array = cs["chords"].map(func(c): return [c[0], maj if c[1] == "maj" else mn])
		return {"step": 60.0 / float(cs["bpm"]) / 4.0, "chords": cch + cch}
	if track.begins_with("battle_"):
		var st: Dictionary = BATTLES[track.substr(7)]
		var ch: Array = st["chords"].map(func(c): return [c[0], maj if c[1] == "maj" else mn])
		if ch.size() < 16:
			ch = ch + ch   # (round twice, the lead finding a new line the second time)
		return {"step": 60.0 / float(st["bpm"]) / 4.0, "chords": ch}
	if track == "calm":
		return {"step": 60.0 / 84.0 / 4.0, "chords": [[48, [0, 4, 7]], [45, [0, 3, 7]], [41, [0, 4, 7]], [43, [0, 4, 7]],
				[48, [0, 4, 7]], [45, [0, 3, 7]], [41, [0, 4, 7]], [43, [0, 4, 7, 10]]]}
	var am := mn
	return {"step": 60.0 / 138.0 / 4.0, "chords": [[57, am], [53, maj], [55, maj], [52, maj], [57, am], [53, maj], [55, maj], [52, maj],
			[53, maj], [55, maj], [57, am], [57, am], [50, am], [55, maj], [48, maj], [52, maj]]}


## A silent buffer as long as one loop of the track.
static func _track_buffer(info: Dictionary) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(int(info["chords"].size() * 16 * info["step"] * RATE) + 1)
	return buf


## One Bard instrument's part for a track, the same length and chords, so it can
## play along in time. Instruments are named after their note sounds: "note" (the
## lute), "pluck" (pipa), "reed" (mouth instrument), "flute" and "drum".
static func _compose_part(track: String, instrument: String) -> AudioStreamWAV:
	var info := _track_info(track)
	var step: float = info["step"]
	var chords: Array = info["chords"]
	var buf := _track_buffer(info)
	var busy := track.begins_with("battle")
	for b in chords.size():
		var root: int = chords[b][0]
		var tones: Array = chords[b][1]
		var t0: float = b * 16 * step
		match instrument:
			"note":
				# Lute: bright plucks on the offbeats.
				for i in 8:
					var midi: int = root + 24 + tones[(i + b) % tones.size()]
					_voice(buf, int((t0 + (i * 2 + 1) * step) * RATE), step * 1.6, _hz(midi), _hz(midi), "square", 0.045, 3.0, 0.25)
			"pluck":
				# Pipa: a quick tremolo on one chord tone a beat.
				for i in 16:
					if not busy and i % 2 == 1:
						continue
					var midi: int = root + 24 + tones[(i / 4) % tones.size()]
					_voice(buf, int((t0 + i * step) * RATE), step * 0.9, _hz(midi), _hz(midi), "square", 0.035, 2.5, 0.125)
			"reed":
				# Mouth instrument: long reedy notes on the third, then the fifth.
				for half in 2:
					var midi: int = root + 12 + tones[mini(1 + half, tones.size() - 1)]
					_voice(buf, int((t0 + half * 8 * step) * RATE), step * 7.6, _hz(midi), _hz(midi), "square", 0.04, 0.5, 0.35)
			"flute":
				# Flute: a high countermelody, a note a beat (two in battle).
				var shape := [2, 1, 0, 1, 2, 3, 2, 1]
				var per := 8 if busy else 4
				for i in per:
					var sh: int = shape[(i + b) % shape.size()]
					var midi: int = root + 24 + tones[sh % tones.size()] + (12 if sh == 3 else 0)
					var at := int((t0 + i * (16 / per) * step) * RATE)
					_voice(buf, at, step * (16 / per) * 0.9, _hz(midi), _hz(midi), "sine", 0.06, 0.8)
					_voice(buf, at, 0.05, 6000.0, 6000.0, "noise", 0.008, 2.0, 0.5, [], 31 + i)
			"violin":
				# Violin: a singing line over the chords, an eighth at a time (quarters when calm).
				var per := 8 if busy else 4
				for i in per:
					var midi: int = root + 24 + tones[(i * 2 + b) % tones.size()] + (12 if i == per - 1 else 0)
					_voice(buf, int((t0 + i * (16 / per) * step) * RATE), step * (16 / per) * 1.05, _hz(midi), _hz(midi), "saw", 0.03, 0.4)
			"cello":
				# Cello: deep bowed notes, the root then the fifth.
				for half in 2:
					var midi: int = root - (0 if half == 0 else 5)
					_voice(buf, int((t0 + half * 8 * step) * RATE), step * 7.8, _hz(midi), _hz(midi), "saw", 0.05, 0.35)
			"harp":
				# Harp: a rippling run up the chord at the start of each bar.
				for i in 8:
					var midi: int = root + 12 + tones[i % tones.size()] + 12 * (i / tones.size())
					_voice(buf, int((t0 + i * step) * RATE), step * 6.0, _hz(midi), _hz(midi), "tri", 0.035, 2.2)
			"drum":
				# Hand drum: a syncopated beat, with a jingle on the backbeats.
				var hits := [0, 6, 10, 12] if busy else [0, 8, 10]
				for i in hits:
					_voice(buf, int((t0 + i * step) * RATE), 0.16, 210.0, 90.0, "sine", 0.26, 2.0)
				for i in [4, 12]:
					_voice(buf, int((t0 + i * step) * RATE), 0.08, 2400.0, 2400.0, "tri", 0.03, 3.0)
	return _to_stream(buf, true)


## All eight Bard instruments on the field between waves: they play a song together.
## An original D-major piece; the instruments come in one after another (harp and
## cello, then lute and hand drum, then pipa and mouth instrument), the violin carries
## the tune and the flute joins it in harmony for the second half.
static func _compose_ensemble() -> AudioStreamWAV:
	var step := 60.0 / 100.0 / 4.0
	var maj := [0, 4, 7]
	var mn := [0, 3, 7]
	var chords := [[50, maj], [57, maj], [59, mn], [55, maj], [50, maj], [57, maj], [55, maj], [57, maj],
			[59, mn], [55, maj], [50, maj], [57, maj], [55, maj], [57, maj], [50, maj], [50, maj]]
	var melody := [
		[[74, 4], [76, 4], [78, 4], [81, 4]], [[81, 6], [79, 2], [76, 8]], [[78, 4], [74, 4], [78, 4], [83, 4]], [[81, 4], [79, 4], [78, 8]],
		[[74, 2], [76, 2], [78, 4], [81, 4], [78, 4]], [[76, 8], [73, 4], [76, 4]], [[74, 4], [71, 4], [74, 4], [79, 4]], [[76, 12], [73, 4]],
		[[78, 4], [83, 4], [81, 4], [78, 4]], [[79, 6], [78, 2], [76, 8]], [[74, 4], [78, 4], [81, 8]], [[85, 4], [83, 4], [81, 8]],
		[[83, 6], [81, 2], [79, 4], [78, 4]], [[76, 4], [78, 4], [79, 4], [81, 4]], [[86, 8], [81, 8]], [[74, 16]],
	]
	var buf := PackedFloat32Array()
	buf.resize(int(chords.size() * 16 * step * RATE) + 1)
	for b in chords.size():
		var root: int = chords[b][0]
		var tones: Array = chords[b][1]
		var t0 := b * 16 * step
		# Harp: a ripple up the chord every bar (the opening two bars on their own, louder).
		for i in 8:
			var midi: int = root + 12 + tones[i % 3] + 12 * (i / 3)
			_voice(buf, int((t0 + i * step) * RATE), step * 6.0, _hz(midi), _hz(midi), "tri", 0.06 if b < 2 else 0.035, 2.2)
		# Cello: the bass, bowed in half notes.
		for half in 2:
			var midi: int = root - 12 + (0 if half == 0 else 7)
			_voice(buf, int((t0 + half * 8 * step) * RATE), step * 7.8, _hz(midi), _hz(midi), "saw", 0.06, 0.35)
		if b >= 2:
			# Lute on the offbeats, hand drum underneath.
			for i in 8:
				var midi: int = root + 12 + tones[(i + b) % 3]
				_voice(buf, int((t0 + (i * 2 + 1) * step) * RATE), step * 1.6, _hz(midi), _hz(midi), "square", 0.035, 3.0, 0.25)
			for i in [0, 6, 10, 12]:
				_voice(buf, int((t0 + i * step) * RATE), 0.16, 210.0, 90.0, "sine", 0.24, 2.0)
			for i in [4, 12]:
				_voice(buf, int((t0 + i * step) * RATE), 0.08, 2400.0, 2400.0, "tri", 0.03, 3.0)
		if b >= 4:
			# Pipa tremolo on the fifth, mouth instrument holding the third.
			for i in 16:
				var midi: int = root + 19
				_voice(buf, int((t0 + i * step) * RATE), step * 0.9, _hz(midi), _hz(midi), "square", 0.022, 2.5, 0.125)
			_voice(buf, int(t0 * RATE), step * 15.5, _hz(root + 12 + tones[1]), _hz(root + 12 + tones[1]), "square", 0.03, 0.4, 0.35)
		# Violin: the tune. Flute: a harmony above it in the second half.
		var at := t0
		for note in melody[b]:
			var len: float = step * note[1]
			_voice(buf, int(at * RATE), len * 1.02, _hz(note[0]), _hz(note[0]), "saw", 0.05, 0.5)
			if b >= 8:
				# The nearest chord note at least a minor third above the tune.
				var above := 999
				for tone in tones:
					var cand: int = root + tone
					while cand < note[0] + 3:
						cand += 12
					above = mini(above, cand)
				_voice(buf, int(at * RATE), len, _hz(above), _hz(above), "sine", 0.045, 0.7)
			at += len
	return _to_stream(buf, true)


## Between waves: a gentle C-major loop. Triangle arpeggios over a soft bass, with a
## slow sine melody on top.
static func _compose_calm() -> AudioStreamWAV:
	var info := _track_info("calm")
	var step: float = info["step"]
	var chords: Array = info["chords"]
	var bar := 16
	var buf := _track_buffer(info)
	var melody := [[76, 8], [74, 4], [72, 4], [72, 8], [69, 8], [69, 6], [72, 2], [74, 8], [71, 8], [74, 8],
			[76, 4], [79, 4], [76, 8], [72, 8], [77, 6], [76, 2], [74, 8], [74, 12], [71, 4]]
	for b in chords.size():
		var root: int = chords[b][0]
		var tones: Array = chords[b][1]
		var t0 := b * bar * step
		# Bass: the root on beats one and three.
		for beat in [0, 8]:
			_voice(buf, int((t0 + beat * step) * RATE), step * 8, _hz(root - 12), _hz(root - 12), "tri", 0.22, 0.8)
		# Arpeggio: chord tones in eighths, up and back.
		var order := [0, 1, 2, 3, 2, 1, 0, 1]
		for i in 8:
			var k: int = order[i] % (tones.size() + 1)
			var midi: int = root + 12 + (tones[k] if k < tones.size() else 12)
			_voice(buf, int((t0 + i * 2 * step) * RATE), step * 3, _hz(midi), _hz(midi), "tri", 0.09, 1.5)
	var at := 0.0
	for note in melody:
		_voice(buf, int(at * RATE), step * note[1] * 1.1, _hz(note[0]), _hz(note[0]), "sine", 0.12, 0.7)
		at += step * note[1]
	return _to_stream(buf, true)


## A melody as [[midi, sixteenths], ...] per bar, played from bar 0 with this voice.
static func _melody(buf: PackedFloat32Array, step: float, bars: Array, wave: String, vol: float, curve: float, duty := 0.5, legato := 1.0) -> void:
	var at := 0.0
	for bar in bars:
		for note in bar:
			var len: float = step * note[1]
			_voice(buf, int(at * RATE), len * legato, _hz(note[0]), _hz(note[0]), wave, vol, curve, duty)
			at += len


## The title screen and the campaign map: a heroic march in D major. A fanfare theme on
## a bright pulse lead (doubled softly an octave down), brassy held chords, a walking
## triangle bass, timpani on the downbeats and a snare that rolls into each half.
static func _compose_title() -> AudioStreamWAV:
	var info := _track_info("title")
	var step: float = info["step"]
	var chords: Array = info["chords"]
	var buf := _track_buffer(info)
	var theme := [
		[[74, 4], [74, 2], [78, 2], [81, 8]], [[81, 6], [79, 2], [76, 8]], [[78, 4], [74, 4], [78, 4], [83, 4]], [[81, 8], [79, 8]],
		[[74, 4], [74, 2], [78, 2], [81, 4], [86, 4]], [[85, 6], [83, 2], [81, 8]], [[83, 4], [81, 4], [79, 4], [78, 4]], [[76, 12], [69, 4]],
		[[78, 4], [81, 4], [83, 8]], [[86, 6], [83, 2], [79, 8]], [[81, 4], [78, 4], [74, 4], [78, 4]], [[76, 8], [73, 8]],
		[[79, 4], [83, 4], [86, 4], [83, 4]], [[85, 6], [81, 2], [76, 8]], [[86, 8], [81, 4], [78, 4]], [[74, 16]],
	]
	_melody(buf, step, theme, "square", 0.075, 0.7, 0.25, 0.95)
	var low := []
	for bar in theme:
		var b := []
		for n in bar:
			b.append([n[0] - 12, n[1]])
		low.append(b)
	_melody(buf, step, low, "tri", 0.04, 0.8)
	for b in chords.size():
		var root: int = chords[b][0]
		var tones: Array = chords[b][1]
		var t0: float = b * 16 * step
		# Brass: the chord held through the bar.
		for tone in tones:
			_voice(buf, int(t0 * RATE), step * 15.5, _hz(root + 12 + tone), _hz(root + 12 + tone), "square", 0.022, 0.5, 0.5)
		# Walking bass in quarters.
		for q in 4:
			var midi: int = root - 12 + [0, 7, 12, 7][q]
			_voice(buf, int((t0 + q * 4 * step) * RATE), step * 3.6, _hz(midi), _hz(midi), "tri", 0.2, 1.0)
		# Timpani on one, kick on three, march snare on two and four (a roll at each half's end).
		_voice(buf, int(t0 * RATE), 0.35, _hz(root - 12), _hz(root - 14), "sine", 0.32, 1.6)
		_voice(buf, int((t0 + 8 * step) * RATE), 0.14, 120.0, 45.0, "sine", 0.3, 2.0)
		var snare := [4, 12] if b % 8 != 7 else [4, 10, 12, 13, 14, 15]
		for i in snare:
			_voice(buf, int((t0 + i * step) * RATE), 0.1, 3500.0, 1500.0, "noise", 0.13, 2.5, 0.5, [], 300 + b * 16 + i)
	return _to_stream(buf, true)


## The prologue and cutscenes: a slow, wistful air in A minor. A breathy sine melody
## over a slow triangle arpeggio and a low bowed pad, with a harp ripple opening each phrase.
static func _compose_story() -> AudioStreamWAV:
	var info := _track_info("story")
	var step: float = info["step"]
	var chords: Array = info["chords"]
	var buf := _track_buffer(info)
	var air := [
		[[76, 8], [72, 4], [74, 4]], [[72, 8], [69, 8]], [[67, 4], [72, 4], [76, 8]], [[74, 12], [71, 4]],
		[[76, 8], [79, 4], [76, 4]], [[77, 8], [72, 8]], [[79, 6], [77, 2], [76, 8]], [[71, 8], [68, 8]],
		[[72, 8], [69, 8]], [[71, 4], [74, 4], [79, 8]], [[76, 12], [74, 4]], [[72, 8], [69, 8]],
		[[74, 8], [77, 8]], [[76, 4], [72, 4], [69, 8]], [[71, 8], [68, 4], [71, 4]], [[69, 16]],
	]
	_melody(buf, step, air, "sine", 0.11, 0.5, 0.5, 1.05)
	for b in chords.size():
		var root: int = chords[b][0]
		var tones: Array = chords[b][1]
		var t0: float = b * 16 * step
		_voice(buf, int(t0 * RATE), step * 15.8, _hz(root - 12), _hz(root - 12), "saw", 0.035, 0.3)
		_voice(buf, int(t0 * RATE), step * 15.8, _hz(root - 5), _hz(root - 5), "saw", 0.02, 0.3)
		var order := [0, 1, 2, 3, 2, 1, 0, 2]
		for i in 8:
			var k: int = order[i]
			var midi: int = root + 12 + (tones[k] if k < tones.size() else 12)
			_voice(buf, int((t0 + i * 2 * step) * RATE), step * 4.0, _hz(midi), _hz(midi), "tri", 0.06, 1.2)
		if b % 4 == 0:
			for i in 6:
				var midi: int = root + 24 + tones[i % 3] + 12 * (i / 3)
				_voice(buf, int((t0 + i * 0.5 * step) * RATE), step * 6.0, _hz(midi), _hz(midi), "tri", 0.03, 2.2)
	return _to_stream(buf, true)


## The Ogre King and his heralds: dread in D Phrygian. Low saw drones, a slow war drum,
## a creeping D, E-flat, D, A motif on a hollow pulse, chain clanks, and a dissonant stab
## (the tritone) before the loop comes round.
static func _compose_villain() -> AudioStreamWAV:
	var info := _track_info("villain")
	var step: float = info["step"]
	var chords: Array = info["chords"]
	var buf := _track_buffer(info)
	for b in chords.size():
		var root: int = chords[b][0]
		var tones: Array = chords[b][1]
		var t0: float = b * 16 * step
		_voice(buf, int(t0 * RATE), step * 16.0, _hz(root - 12), _hz(root - 12), "saw", 0.07, 0.15)
		_voice(buf, int(t0 * RATE), step * 16.0, _hz(root - 5), _hz(root - 5), "saw", 0.035, 0.15)
		# A low choir: the chord's third and fifth, hummed.
		_voice(buf, int(t0 * RATE), step * 15.5, _hz(root + 12 + tones[1]), _hz(root + 12 + tones[1]), "sine", 0.05, 0.3)
		# War drum: boom, boom ... boom-boom.
		for i in [0, 6, 8, 14]:
			_voice(buf, int((t0 + i * step) * RATE), 0.45, 75.0, 32.0, "sine", 0.55 if i == 0 else 0.4, 1.5)
		for i in [4, 12]:
			_voice(buf, int((t0 + i * step) * RATE), 0.07, 5200.0, 2600.0, "noise", 0.07, 3.0, 0.5, [], 500 + b * 16 + i)
	# The motif, twice: in the first bar, and again an octave down in the third.
	var motif := [[74, 4], [75, 4], [74, 4], [69, 4]]
	for start in [[0, 0], [2, -12], [4, 0]]:
		var at: float = start[0] * 16 * step
		for n in motif:
			_voice(buf, int(at * RATE), step * n[1] * 0.9, _hz(n[0] + start[1]), _hz(n[0] + start[1]), "square", 0.05, 0.8, 0.125)
			at += step * n[1]
	# The stab: A and E-flat together, hard, at the turn.
	var turn := 6 * 16 * step + 8 * step
	for midi in [57, 63, 69]:
		_voice(buf, int(turn * RATE), step * 6.0, _hz(midi), _hz(midi), "saw", 0.06, 1.2)
	return _to_stream(buf, true)


## The campaign map: a travelling song in F major, the road ahead. A flute-like lead
## that wanders up and settles, harp arpeggios rolling in eighths, a plucked bass on
## the beats, and a soft shaker keeping the walking pace.
static func _compose_map() -> AudioStreamWAV:
	var info := _track_info("map")
	var step: float = info["step"]
	var chords: Array = info["chords"]
	var buf := _track_buffer(info)
	var tune := [
		[[72, 4], [77, 4], [76, 2], [74, 2], [72, 4]], [[74, 6], [77, 2], [81, 8]], [[79, 4], [77, 2], [74, 2], [70, 8]], [[72, 12], [69, 2], [70, 2]],
		[[72, 4], [77, 4], [81, 4], [84, 4]], [[81, 6], [79, 2], [76, 8]], [[74, 4], [77, 4], [82, 4], [81, 2], [79, 2]], [[79, 12], [76, 4]],
		[[74, 4], [77, 4], [81, 8]], [[82, 4], [81, 2], [79, 2], [77, 8]], [[77, 4], [81, 4], [84, 6], [81, 2]], [[79, 12], [76, 4]],
		[[74, 6], [72, 2], [69, 4], [74, 4]], [[70, 4], [74, 4], [79, 4], [77, 4]], [[76, 4], [79, 4], [76, 4], [72, 4]], [[77, 16]],
	]
	_melody(buf, step, tune, "sine", 0.1, 0.9, 0.5, 0.9)
	for b in chords.size():
		var root: int = chords[b][0]
		var tones: Array = chords[b][1]
		var t0: float = b * 16 * step
		# Harp: the chord rolling up and back in eighths.
		var order := [0, 1, 2, 3, 2, 1, 2, 1]
		for i in 8:
			var k: int = order[i]
			var midi: int = root + 12 + (tones[k] if k < tones.size() else 12)
			_voice(buf, int((t0 + i * 2 * step) * RATE), step * 3.0, _hz(midi), _hz(midi), "tri", 0.065, 1.8)
		# A soft pad under it.
		for tone in tones:
			_voice(buf, int(t0 * RATE), step * 15.5, _hz(root + tone), _hz(root + tone), "square", 0.012, 0.4, 0.5)
		# Plucked bass: root and fifth on the beats.
		for q in 4:
			var midi: int = root - 12 + [0, 7, 0, 7][q]
			_voice(buf, int((t0 + q * 4 * step) * RATE), step * 2.5, _hz(midi), _hz(midi), "tri", 0.18, 2.0)
		# The shaker, on the off-beats.
		for i in [2, 6, 10, 14]:
			_voice(buf, int((t0 + i * step) * RATE), 0.05, 7000.0, 5000.0, "noise", 0.04, 3.0, 0.5, [], 700 + b * 16 + i)
	return _to_stream(buf, true)


## The mountains' peaceful music, between waves: a folk air in G Mixolydian. A whistled
## tune over a drone, a dulcimer plucking the chords, and a soft frame drum.
static func _compose_mountain() -> AudioStreamWAV:
	var info := _track_info("mountain")
	var step: float = info["step"]
	var chords: Array = info["chords"]
	var buf := _track_buffer(info)
	var tune := [
		[[79, 4], [81, 2], [83, 2], [86, 8]], [[84, 4], [81, 4], [77, 8]], [[79, 4], [76, 4], [72, 8]], [[74, 6], [76, 2], [79, 8]],
		[[83, 4], [86, 4], [88, 4], [86, 4]], [[84, 8], [81, 8]], [[81, 4], [79, 4], [76, 4], [72, 4]], [[74, 12], [78, 4]],
	]
	_melody(buf, step, tune, "sine", 0.1, 0.7, 0.5, 0.95)
	for b in chords.size():
		var root: int = chords[b][0]
		var tones: Array = chords[b][1]
		var t0: float = b * 16 * step
		# The drone: G and D under everything.
		_voice(buf, int(t0 * RATE), step * 16.0, _hz(31), _hz(31), "tri", 0.12, 0.2)
		_voice(buf, int(t0 * RATE), step * 16.0, _hz(38), _hz(38), "tri", 0.07, 0.2)
		# Dulcimer: plucked chord tones in eighths.
		var order := [0, 2, 1, 2, 0, 2, 1, 3]
		for i in 8:
			var k: int = order[i]
			var midi: int = root + 12 + (tones[k] if k < tones.size() else 12)
			_voice(buf, int((t0 + i * 2 * step) * RATE), step * 2.5, _hz(midi), _hz(midi), "square", 0.045, 3.0, 0.125)
		# Frame drum.
		for i in [0, 6, 8]:
			_voice(buf, int((t0 + i * step) * RATE), 0.14, 160.0, 70.0, "sine", 0.2, 2.0)
	return _to_stream(buf, true)


## During waves: a driving A-minor loop. Square lead and bass, a thin pulse
## arpeggio, and kick, snare and hi-hat.
static func _compose_battle() -> AudioStreamWAV:
	var info := _track_info("battle")
	var step: float = info["step"]
	var chords: Array = info["chords"]
	var bar := 16
	var buf := _track_buffer(info)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	# Lead rhythm per bar: [step, length]. Phrases repeat with a twist.
	var rhythm_a := [[0, 3], [3, 1], [4, 2], [6, 2], [8, 4], [12, 2], [14, 2]]
	var rhythm_b := [[0, 2], [2, 2], [4, 4], [8, 3], [11, 1], [12, 4]]
	var last := 69
	var phrase := {}   # bar -> notes, so bars 5-8 echo bars 1-4
	for b in chords.size():
		var root: int = chords[b][0]
		var tones: Array = chords[b][1]
		var t0 := b * bar * step
		# Bass: driving eighths, root with an octave jump.
		for i in 8:
			var midi: int = root - 12 + (12 if i % 4 == 2 else 0)
			_voice(buf, int((t0 + i * 2 * step) * RATE), step * 1.8, _hz(midi), _hz(midi), "square", 0.1, 1.2, 0.5)
		# Arpeggio: a quiet thin pulse on every sixteenth.
		for i in 16:
			var k: int = [0, 1, 2, 1][i % 4]
			var midi: int = root + 12 + tones[k]
			_voice(buf, int((t0 + i * step) * RATE), step * 0.9, _hz(midi), _hz(midi), "square", 0.035, 2.0, 0.125)
		# Drums.
		for i in 16:
			var at := int((t0 + i * step) * RATE)
			if i == 0 or i == 8 or (i == 10 and b % 2 == 1):
				_voice(buf, at, 0.14, 130.0, 40.0, "sine", 0.45, 2.0)
			if i == 4 or i == 12:
				_voice(buf, at, 0.12, 3500.0, 1200.0, "noise", 0.2, 2.5, 0.5, [], 77 + i)
			if i % 2 == 0:
				_voice(buf, at, 0.03, 9000.0, 9000.0, "noise", 0.05, 3.0, 0.5, [], 99 + i)
		# Lead: chord tones, moving to the nearest one each time.
		var notes := []
		if phrase.has(b - 4) and b >= 4 and b < 8 and b != 7:
			notes = phrase[b - 4]
		else:
			var rhythm: Array = rhythm_a if b < 8 else rhythm_b
			for r in rhythm:
				var options := []
				for oct in [12, 24]:
					for tone in tones:
						options.append(root + oct + tone)
				options.sort_custom(func(x, y): return absi(x - last) < absi(y - last))
				var pick: int = options[rng.randi_range(0, mini(2, options.size() - 1))]
				pick = clampi(pick, 64, 84)
				notes.append([r[0], r[1], pick])
				last = pick
			phrase[b] = notes
		for nt in notes:
			_voice(buf, int((t0 + nt[0] * step) * RATE), step * nt[1] * 0.95, _hz(nt[2]), _hz(nt[2]), "square", 0.07, 0.9, 0.5)
	return _to_stream(buf, true)


## A map's own battle music, from its style (BATTLES): the same build as the meadow's
## (bass, arpeggio, drums and a lead finding its way through the chords, its first phrase
## echoed), each part in the style's own pattern, tempo, key and sound.
static func _compose_battle_style(name: String) -> AudioStreamWAV:
	var st: Dictionary = BATTLES[name]
	var info := _track_info("battle_" + name)
	var step: float = info["step"]
	var chords: Array = info["chords"]
	var buf := _track_buffer(info)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(st["seed"])
	var lo: int = st["range"][0]
	var hi: int = st["range"][1]
	var lead: String = st["lead"]
	var rhythms := [[[0, 3], [3, 1], [4, 2], [6, 2], [8, 4], [12, 2], [14, 2]], [[0, 2], [2, 2], [4, 4], [8, 3], [11, 1], [12, 4]],
			[[0, 4], [4, 2], [6, 2], [8, 2], [10, 2], [12, 4]], [[0, 1], [1, 1], [2, 2], [4, 2], [6, 2], [8, 6], [14, 2]]]
	var ra: Array = rhythms[int(st["seed"]) % rhythms.size()]
	var rb: Array = rhythms[(int(st["seed"]) / 3 + 1) % rhythms.size()]
	var last := (lo + hi) / 2
	var phrase := {}
	var n := chords.size()
	for b in n:
		var root: int = chords[b][0]
		var tones: Array = chords[b][1]
		var t0 := b * 16 * step
		# Bass.
		match st["bass"]:
			"gallop":
				for beat in 4:
					for k in [0, 2, 3]:
						var midi: int = root - 12 + (7 if k == 3 and beat % 2 == 1 else 0)
						_voice(buf, int((t0 + (beat * 4 + k) * step) * RATE), step * (1.8 if k == 0 else 0.9), _hz(midi), _hz(midi), "square", 0.09, 1.4, 0.5)
			"offbeat":
				for i in 8:
					var midi: int = root - 12 + (12 if i % 2 == 1 else 0)
					_voice(buf, int((t0 + (i * 2 + (1 if i % 2 == 1 else 0)) * step) * RATE), step * 1.6, _hz(midi), _hz(midi), "square", 0.1, 1.2, 0.5)
			"pedal":
				for i in 4:
					var midi: int = root - 12
					_voice(buf, int((t0 + i * 4 * step) * RATE), step * 3.8, _hz(midi), _hz(midi), "saw", 0.08, 0.8, 0.5)
					_voice(buf, int((t0 + i * 4 * step) * RATE), step * 3.8, _hz(midi - 12), _hz(midi - 12), "tri", 0.12, 0.8, 0.5)
			_:
				for i in 8:
					var midi: int = root - 12 + (12 if i % 4 == 2 else 0)
					_voice(buf, int((t0 + i * 2 * step) * RATE), step * 1.8, _hz(midi), _hz(midi), "square", 0.1, 1.2, 0.5)
		# Arpeggio.
		match st["arp"]:
			"up":
				for i in 16:
					var midi: int = root + 12 + tones[i % tones.size()] + 12 * ((i / tones.size()) % 2)
					_voice(buf, int((t0 + i * step) * RATE), step * 0.9, _hz(midi), _hz(midi), "square", 0.03, 2.0, 0.125)
			"triplet":
				for i in 12:
					var midi: int = root + 12 + tones[i % tones.size()]
					_voice(buf, int((t0 + i * step * 16.0 / 12.0) * RATE), step, _hz(midi), _hz(midi), "tri", 0.05, 2.0)
			"pendulum":
				for i in 16:
					var k: int = [0, 1, 2, 1][i % 4]
					var midi: int = root + 12 + tones[k]
					_voice(buf, int((t0 + i * step) * RATE), step * 0.9, _hz(midi), _hz(midi), "square", 0.035, 2.0, 0.125)
		# Drums.
		for i in 16:
			var at := int((t0 + i * step) * RATE)
			match st["drums"]:
				"war":
					# Great drums on the beat, the snare on two and four, a roll into each
					# phrase, a crash at its head.
					if i % 4 == 0:
						_voice(buf, at, 0.32, 95.0 if i % 8 == 0 else 120.0, 38.0, "sine", 0.55, 1.6)
					if i in [4, 12]:
						_voice(buf, at, 0.12, 3200.0, 1100.0, "noise", 0.22, 2.2, 0.5, [], 71 + i)
					if b % 4 == 3 and i >= 12:
						_voice(buf, at, 0.1, 160.0 - (i - 12) * 15.0, 60.0, "sine", 0.4, 2.0)
						_voice(buf, at + int(step * 0.5 * RATE), 0.05, 2800.0, 1200.0, "noise", 0.12, 2.5, 0.5, [], 91 + i)
					if b % 4 == 0 and i == 0:
						_voice(buf, at, 0.9, 7000.0, 3500.0, "noise", 0.1, 1.2, 0.5, [], 333)
				"march":
					if i % 4 == 0:
						_voice(buf, at, 0.14, 120.0, 40.0, "sine", 0.45, 2.0)
					if i in [4, 12] or (i in [13, 14, 15] and b % 2 == 1):
						_voice(buf, at, 0.08, 3800.0, 1500.0, "noise", 0.18, 3.0, 0.5, [], 77 + i)
				"tribal":
					if i in [0, 3, 6, 10, 12] :
						_voice(buf, at, 0.16, 160.0 if i % 2 == 0 else 220.0, 60.0, "sine", 0.4, 2.0)
					if i in [8, 14]:
						_voice(buf, at, 0.1, 2500.0, 900.0, "noise", 0.16, 2.5, 0.5, [], 55 + i)
				"halftime":
					if i == 0 or (i == 10 and b % 2 == 0):
						_voice(buf, at, 0.18, 110.0, 35.0, "sine", 0.5, 1.8)
					if i == 8:
						_voice(buf, at, 0.16, 3000.0, 900.0, "noise", 0.24, 2.0, 0.5, [], 66)
					if i % 4 == 2:
						_voice(buf, at, 0.04, 7000.0, 7000.0, "noise", 0.04, 3.0, 0.5, [], 88 + i)
				_:
					if i == 0 or i == 8 or (i == 10 and b % 2 == 1):
						_voice(buf, at, 0.14, 130.0, 40.0, "sine", 0.45, 2.0)
					if i == 4 or i == 12:
						_voice(buf, at, 0.12, 3500.0, 1200.0, "noise", 0.2, 2.5, 0.5, [], 77 + i)
					if i % 2 == 0:
						_voice(buf, at, 0.03, 9000.0, 9000.0, "noise", 0.05, 3.0, 0.5, [], 99 + i)
		# Lead: chord tones, each near the last; the first phrase comes back once. (Dawnspire's:
		# the hymn in the first four bars of every eight.)
		var notes := []
		var half := n / 2
		if st.get("motif", false) and b % 8 < 4:
			for m in DAWN_MOTIF[b % 4]:
				var midi: int = root + 12 + int(tones[int(m[2]) % tones.size()]) + 12 * int(m[3])
				while midi > hi:
					midi -= 12
				while midi < lo:
					midi += 12
				notes.append([m[0], m[1], midi])
				last = midi
		elif b >= half / 2 and b < half and phrase.has(b - half / 2) and b != half - 1:
			notes = phrase[b - half / 2]
		else:
			for r in (ra if b < half else rb):
				var options := []
				for oct in [12, 24]:
					for tone in tones:
						options.append(root + oct + tone)
				options.sort_custom(func(x, y): return absi(x - last) < absi(y - last))
				var pick: int = clampi(options[rng.randi_range(0, mini(2, options.size() - 1))], lo, hi)
				notes.append([r[0], r[1], pick])
				last = pick
			phrase[b] = notes
		for nt in notes:
			_voice(buf, int((t0 + nt[0] * step) * RATE), step * nt[1] * 0.95, _hz(nt[2]), _hz(nt[2]), lead,
					0.075 if lead == "tri" else (0.05 if lead == "saw" else 0.07), 0.9, 0.5)
			if st.get("horns", false):
				# The horns: the line an octave down, brassy and broad.
				_voice(buf, int((t0 + nt[0] * step) * RATE), step * nt[1] * 0.98, _hz(nt[2] - 12), _hz(nt[2] - 12), "saw", 0.035, 0.6, 0.5)
				_voice(buf, int((t0 + nt[0] * step) * RATE), step * nt[1] * 0.98, _hz(nt[2] - 12) * 1.004, _hz(nt[2] - 12) * 1.004, "square", 0.018, 0.6, 0.35)
		if st.get("choir", false):
			# The choir: the chord held under the bar, voices a hair apart.
			for k in tones.size():
				var midi: int = root + 12 + int(tones[k])
				for d in [0.997, 1.003]:
					_voice(buf, int(t0 * RATE), step * 15.8, _hz(midi) * d, _hz(midi) * d, "sine", 0.022, 0.25)
	return _to_stream(buf, true)



## A map's own peaceful music from its style (CALMS): a slow tune in long notes, wandering
## through the style's scale near the chord, round twice (a new line the second time),
## over its accompaniment and percussion, with the touches of the place.
static func _compose_calm_style(name: String) -> AudioStreamWAV:
	var st: Dictionary = CALMS[name]
	var info := _track_info("calm_" + name)
	var step: float = info["step"]
	var chords: Array = info["chords"]
	var buf := _track_buffer(info)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(st["seed"]) * 7919
	var lo: int = st["range"][0]
	var hi: int = st["range"][1]
	var scale: Array = {"major": [0, 2, 4, 5, 7, 9, 11], "minor": [0, 2, 3, 5, 7, 8, 10], "penta": [0, 2, 4, 7, 9]}[st["scale"]]
	var rhythms := [[[0, 6], [6, 2], [8, 8]], [[0, 4], [4, 4], [8, 6], [14, 2]], [[0, 8], [8, 4], [12, 4]],
			[[0, 3], [3, 1], [4, 4], [8, 8]], [[0, 12], [12, 4]], [[0, 4], [4, 2], [6, 2], [8, 8]]]
	var tune := []
	var last := (lo + hi) / 2
	var key: int = chords[0][0] % 12
	for b in chords.size():
		var root: int = chords[b][0]
		var tones: Array = chords[b][1]
		var bar := []
		var rh: Array = rhythms[rng.randi() % rhythms.size()] if b % 4 != 3 else [[0, 12], [12, 4]]
		for k in rh.size():
			var on_beat: bool = int(rh[k][0]) % 8 == 0
			var pick := last
			var best := 99
			for tries in 8:
				var cand: int
				if on_beat or rng.randf() < 0.5:
					cand = root + tones[rng.randi() % tones.size()] + 12 * rng.randi_range(1, 3)
				else:
					cand = key + scale[rng.randi() % scale.size()] + 12 * rng.randi_range(4, 7)
				if cand < lo or cand > hi:
					continue
				var d := absi(cand - last) + (6 if cand == last else 0)
				if d < best:
					best = d
					pick = cand
			if b % 4 == 3 and k == 0:
				pick = root + 12 * int(round((last - root) / 12.0))   # a phrase comes to rest on the chord's root
				pick = clampi(pick, lo, hi)
			bar.append([pick, rh[k][1]])
			last = pick
		tune.append(bar)
	var lead: String = st["lead"]
	_melody(buf, step, tune, lead, 0.1 if lead == "sine" else (0.08 if lead == "tri" else 0.045), 0.8, 0.5 if lead != "square" else 0.25, 1.1)
	for b in chords.size():
		var root: int = chords[b][0]
		var tones: Array = chords[b][1]
		var t0: float = b * 16 * step
		# The bass: a soft root under each bar (the drone holds its own).
		if st["accomp"] != "drone":
			_voice(buf, int(t0 * RATE), step * 8.0, _hz(root - 12), _hz(root - 12), "tri", 0.1, 0.8)
		match st["accomp"]:
			"ripple":
				for i in 6:
					var midi: int = root + 12 + tones[i % tones.size()] + 12 * (i / tones.size())
					_voice(buf, int((t0 + i * 1.5 * step) * RATE), step * 6.0, _hz(midi), _hz(midi), "tri", 0.045, 2.2)
			"drone":
				_voice(buf, int(t0 * RATE), step * 16.0, _hz(root - 12), _hz(root - 12), "tri", 0.1, 0.25)
				_voice(buf, int(t0 * RATE), step * 16.0, _hz(root - 5), _hz(root - 5), "sine", 0.045, 0.25)
			"pluck":
				for beat in 4:
					for tone in tones:
						var midi: int = root + 12 + tone
						_voice(buf, int((t0 + (beat * 4 + 2) * step) * RATE), step * 1.5, _hz(midi), _hz(midi), "square", 0.022, 2.5, 0.25)
			"waltz":
				for k in 3:
					var at := t0 + k * 16.0 / 3.0 * step
					if k == 0:
						continue
					for tone in tones:
						var midi: int = root + 12 + tone
						_voice(buf, int(at * RATE), step * 2.5, _hz(midi), _hz(midi), "tri", 0.035, 2.0)
			"chimes":
				for i in [0, 6, 11]:
					var midi: int = root + 24 + tones[(i / 5 + b) % tones.size()]
					_voice(buf, int((t0 + i * step) * RATE), step * 8.0, _hz(midi), _hz(midi), "sine", 0.035, 3.0)
			"pads":
				for tone in tones:
					var midi: int = root + tone
					_voice(buf, int(t0 * RATE), step * 16.0, _hz(midi), _hz(midi), "tri", 0.035, 0.3)
		match st["perc"]:
			"hand":
				for i in [0, 10]:
					_voice(buf, int((t0 + i * step) * RATE), 0.16, 150.0, 70.0, "sine", 0.15, 2.0)
			"tambourine":
				for beat in 4:
					_voice(buf, int((t0 + (beat * 4 + 2) * step) * RATE), 0.07, 7000.0, 5000.0, "noise", 0.05, 3.0, 0.5, [], 60 + beat)
			"march":
				for i in [4, 12]:
					_voice(buf, int((t0 + i * step) * RATE), 0.06, 3000.0, 1500.0, "noise", 0.06, 3.0, 0.5, [], 21 + i)
				_voice(buf, int(t0 * RATE), 0.14, 110.0, 55.0, "sine", 0.18, 2.0)
			"heartbeat":
				for i in [0, 2]:
					_voice(buf, int((t0 + i * step) * RATE), 0.14, 80.0, 45.0, "sine", 0.18 if i == 0 else 0.12, 2.0)
		for c in st["color"]:
			match c:
				"birds":
					if b % 4 == 3:
						for k in 3:
							_voice(buf, int((t0 + (8 + k) * step) * RATE), 0.06, 2600.0 + k * 300.0, 3200.0, "sine", 0.03, 2.0)
				"wind":
					if b % 2 == 1:
						_voice(buf, int((t0 + 4 * step) * RATE), step * 10.0, 900.0, 500.0, "noise", 0.028, 0.6, 0.5, [], 40 + b)
				"water":
					for k in 2:
						var at := t0 + rng.randf_range(0, 15) * step
						var f := rng.randf_range(900, 1500)
						_voice(buf, int(at * RATE), 0.05, f, f * 1.6, "sine", 0.04, 2.5)
				"bells":
					if b % 2 == 0:
						_voice(buf, int(t0 * RATE), step * 14.0, _hz(root), _hz(root), "sine", 0.06, 1.2)
						_voice(buf, int(t0 * RATE), step * 10.0, _hz(root + 19), _hz(root + 19), "sine", 0.02, 1.6)
				"crackle":
					for k in 5:
						_voice(buf, int((t0 + rng.randf_range(0, 15.5) * step) * RATE), 0.02, 5000.0, 3000.0, "noise", 0.04, 3.0, 0.5, [], 80 + b * 5 + k)
				"shimmer":
					if b % 2 == 0:
						for k in 4:
							var midi: int = root + 36 + tones[k % tones.size()]
							_voice(buf, int((t0 + (4 + k) * step) * RATE), step * 3.0, _hz(midi), _hz(midi), "sine", 0.018, 2.5)
				"frogs":
					if b % 2 == 0:
						for k in 2:
							_voice(buf, int((t0 + (6 + k * 3) * step) * RATE), 0.09, 180.0, 140.0, "square", 0.03, 1.5, 0.3)
				"owl":
					if b % 4 == 1:
						for k in 2:
							_voice(buf, int((t0 + (6 + k * 3) * step) * RATE), 0.3 if k == 1 else 0.18, 420.0, 380.0, "sine", 0.05, 1.0)
	return _to_stream(buf, true)


## Greenwood between waves: a woodland air in E minor. A breathy flute tune over harp-like
## ripples, a low drone, and a soft hand drum like footfalls on moss.
static func _compose_forest() -> AudioStreamWAV:
	var info := _track_info("forest")
	var step: float = info["step"]
	var chords: Array = info["chords"]
	var buf := _track_buffer(info)
	var tune := [
		[[76, 6], [79, 2], [78, 4], [76, 4]], [[74, 8], [71, 4], [74, 4]], [[72, 6], [74, 2], [76, 8]], [[78, 12], [74, 4]],
		[[76, 4], [79, 4], [83, 6], [81, 2]], [[79, 8], [78, 8]], [[76, 6], [74, 2], [72, 4], [74, 4]], [[78, 16]],
		[[81, 6], [79, 2], [76, 8]], [[76, 4], [79, 4], [81, 8]], [[83, 6], [81, 2], [79, 4], [78, 4]], [[76, 12], [79, 4]],
		[[81, 4], [79, 4], [76, 4], [74, 4]], [[71, 8], [74, 8]], [[72, 6], [74, 2], [78, 8]], [[76, 16]],
	]
	_melody(buf, step, tune, "sine", 0.11, 0.6, 0.5, 1.0)
	for b in chords.size():
		var root: int = chords[b][0]
		var tones: Array = chords[b][1]
		var t0: float = b * 16 * step
		_voice(buf, int(t0 * RATE), step * 16.0, _hz(root - 12), _hz(root - 12), "tri", 0.1, 0.3)
		for i in 6:
			var midi: int = root + 12 + tones[i % tones.size()] + 12 * (i / tones.size())
			_voice(buf, int((t0 + i * 1.5 * step) * RATE), step * 6.0, _hz(midi), _hz(midi), "tri", 0.05, 2.2)
		for i in [0, 10]:
			_voice(buf, int((t0 + i * step) * RATE), 0.16, 150.0, 70.0, "sine", 0.16, 2.0)
		# Now and then a bird.
		if b % 4 == 3:
			for k in 3:
				_voice(buf, int((t0 + (8 + k) * step) * RATE), 0.06, 2600.0 + k * 300.0, 3200.0, "sine", 0.03, 2.0)
	return _to_stream(buf, true)


## Frostmarch between waves: a cold air in D minor. A slow, glassy tune on bell-like sines
## high over a hollow drone, sparse ringing chimes, and the wind gusting through.
static func _compose_snow() -> AudioStreamWAV:
	var info := _track_info("snow")
	var step: float = info["step"]
	var chords: Array = info["chords"]
	var buf := _track_buffer(info)
	var tune := [
		[[74, 8], [77, 4], [76, 4]], [[74, 12], [70, 4]], [[72, 8], [69, 8]], [[69, 16]],
		[[74, 6], [77, 2], [81, 8]], [[79, 8], [77, 8]], [[74, 6], [72, 2], [70, 8]], [[73, 16]],
		[[77, 8], [74, 4], [72, 4]], [[69, 12], [72, 4]], [[74, 6], [76, 2], [77, 8]], [[76, 16]],
		[[74, 4], [77, 4], [79, 4], [77, 4]], [[74, 8], [72, 8]], [[73, 6], [76, 2], [73, 8]], [[74, 16]],
	]
	_melody(buf, step, tune, "sine", 0.1, 0.7, 0.5, 1.6)
	for b in chords.size():
		var root: int = chords[b][0]
		var tones: Array = chords[b][1]
		var t0: float = b * 16 * step
		_voice(buf, int(t0 * RATE), step * 16.0, _hz(root - 12), _hz(root - 12), "tri", 0.09, 0.25)
		_voice(buf, int(t0 * RATE), step * 16.0, _hz(root - 5), _hz(root - 5), "sine", 0.04, 0.25)
		for i in [0, 6, 11]:
			var midi: int = root + 24 + tones[(i / 5) % tones.size()]
			_voice(buf, int((t0 + i * step) * RATE), step * 8.0, _hz(midi), _hz(midi), "sine", 0.035, 3.0)
		if b % 2 == 1:
			# The wind: a long soft hiss that swells and falls.
			_voice(buf, int((t0 + 4 * step) * RATE), step * 10.0, 900.0, 500.0, "noise", 0.025, 0.6, 0.5, [], 40 + b)
	return _to_stream(buf, true)


## The Free Cities between waves: a market dance in G. A bright fiddle-like tune, plucked
## chords on the off-beats, a bouncing bass and a tambourine.
static func _compose_city() -> AudioStreamWAV:
	var info := _track_info("city")
	var step: float = info["step"]
	var chords: Array = info["chords"]
	var buf := _track_buffer(info)
	var tune := [
		[[79, 2], [81, 2], [83, 4], [79, 4], [74, 4]], [[76, 4], [79, 4], [84, 8]], [[81, 2], [83, 2], [81, 4], [78, 4], [74, 4]], [[79, 12], [74, 4]],
		[[76, 4], [79, 4], [83, 4], [81, 4]], [[79, 4], [76, 4], [72, 8]], [[74, 4], [78, 4], [81, 4], [78, 4]], [[74, 16]],
		[[83, 2], [84, 2], [86, 4], [83, 4], [79, 4]], [[79, 4], [83, 4], [88, 8]], [[84, 4], [83, 4], [81, 4], [79, 4]], [[78, 12], [81, 4]],
		[[83, 4], [79, 4], [76, 4], [79, 4]], [[76, 4], [72, 4], [76, 8]], [[78, 2], [79, 2], [81, 4], [78, 8]], [[79, 16]],
	]
	_melody(buf, step, tune, "saw", 0.045, 0.85, 0.5, 0.8)
	for b in chords.size():
		var root: int = chords[b][0]
		var tones: Array = chords[b][1]
		var t0: float = b * 16 * step
		for beat in 4:
			var at := t0 + beat * 4 * step
			var bass: int = root - 12 + (7 if beat % 2 == 1 else 0)
			_voice(buf, int(at * RATE), step * 2.5, _hz(bass), _hz(bass), "tri", 0.11, 1.4)
			for tone in tones:
				var midi: int = root + 12 + tone
				_voice(buf, int((at + 2 * step) * RATE), step * 1.5, _hz(midi), _hz(midi), "square", 0.025, 2.5, 0.25)
			_voice(buf, int((at + 2 * step) * RATE), 0.07, 7000.0, 5000.0, "noise", 0.06, 3.0, 0.5, [], 60 + beat)
		_voice(buf, int((t0 + 15 * step) * RATE), 0.05, 7500.0, 6000.0, "noise", 0.05, 3.0, 0.5, [], 70 + b)
	return _to_stream(buf, true)


## Sable Crossing between waves: a river march in D. A fife tune and its harmony, a marching
## snare and bass drum, and a tuba-like bass walking root and fifth.
static func _compose_river() -> AudioStreamWAV:
	var info := _track_info("river")
	var step: float = info["step"]
	var chords: Array = info["chords"]
	var buf := _track_buffer(info)
	var tune := [
		[[74, 3], [74, 1], [78, 4], [81, 4], [78, 4]], [[79, 4], [83, 4], [81, 8]], [[81, 3], [79, 1], [78, 4], [76, 4], [78, 4]], [[74, 12], [69, 4]],
		[[71, 4], [74, 4], [78, 4], [76, 4]], [[74, 4], [79, 4], [83, 8]], [[81, 4], [79, 4], [78, 4], [76, 4]], [[76, 16]],
		[[74, 3], [74, 1], [78, 4], [81, 4], [86, 4]], [[83, 4], [79, 4], [83, 8]], [[78, 4], [81, 4], [79, 4], [76, 4]], [[81, 12], [78, 4]],
		[[79, 4], [83, 4], [81, 4], [79, 4]], [[78, 4], [76, 4], [74, 8]], [[76, 3], [78, 1], [76, 4], [73, 8]], [[74, 16]],
	]
	_melody(buf, step, tune, "square", 0.06, 0.9, 0.25, 0.9)
	var harmony := []
	for bar in tune:
		harmony.append(bar.map(func(n): return [n[0] - 4, n[1]]))
	_melody(buf, step, harmony, "tri", 0.05, 0.9, 0.5, 0.9)
	for b in chords.size():
		var root: int = chords[b][0]
		var t0: float = b * 16 * step
		for half in 4:
			var midi: int = root - 12 + (7 if half % 2 == 1 else 0)
			_voice(buf, int((t0 + half * 4 * step) * RATE), step * 3.0, _hz(midi), _hz(midi), "square", 0.08, 1.2, 0.5)
		for i in 16:
			var at := int((t0 + i * step) * RATE)
			if i % 8 == 0:
				_voice(buf, at, 0.16, 110.0, 50.0, "sine", 0.3, 2.0)
			if i in [4, 12] or (b % 2 == 1 and i in [13, 14, 15]):
				_voice(buf, at, 0.08, 3600.0, 1600.0, "noise", 0.14, 3.0, 0.5, [], 21 + i)
	return _to_stream(buf, true)
