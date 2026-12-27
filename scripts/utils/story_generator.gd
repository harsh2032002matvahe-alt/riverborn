class_name StoryGenerator
extends RefCounted

## Builds warm, concise hand-painted bank stories for offline return modals.

const OPENINGS := [
	"While you rested, the valley never stopped breathing.",
	"Mist lingered over Highland Valley as your current carved steadily onward.",
	"Through quiet hours, snowmelt whispered past willow roots and stone banks.",
	"Stars crossed the ridge while your river worked with patient grace.",
]

const MILL_LINES := [
	"Your straight stretches hurried along, keeping %d watermill%s spinning through the night.",
	"Swift chutes carried steady energy to %d bankside mill%s, humming like soft drums.",
]

const FARM_LINES := [
	"Gentle bends soaked the earth beneath %d terraced farm%s, swelling the golden rows.",
	"Slow eddies fed %d riverside farm%s with rich, quiet silt.",
]

const CALM_LINES := [
	"Lanterns bobbed along the hamlets as neighbors mended stone weirs and shared bread.",
	"Small flocks drifted past the reeds while children floated bark boats down the bend.",
]

const FLOOD_LINES := [
	"A wild crest spilled over the banks %d time%s, rattling fences before leaving dark, fertile soil behind.",
	"Snowmelt surged %d time%s; cottages took a soaking, yet the wet meadows awoke richer than before.",
]

const CAP_LINES := [
	"You reached the quiet 8-hour rest cap—your river waited peacefully at the brim.",
]


static func build_story(report: Dictionary) -> Dictionary:
	var elapsed := float(report.get("elapsed_seconds", 0.0))
	var capped := bool(report.get("capped", false))
	var flow_gained := float(report.get("flow_gained", 0.0))
	var silt_gained := float(report.get("silt_gained", 0.0))
	var mills := int(report.get("mills", 0))
	var farms := int(report.get("farms", 0))
	var floods := int(report.get("floods", 0))
	var fertile_added := int(report.get("fertile_added", 0))

	var seed_val := int(absf(elapsed) + flow_gained + silt_gained * 3.0)
	var sentences: Array[String] = []
	sentences.append(OPENINGS[seed_val % OPENINGS.size()])

	if mills > 0 and mills >= farms:
		var plural := "" if mills == 1 else "s"
		sentences.append(MILL_LINES[seed_val % MILL_LINES.size()] % [mills, plural])
	elif farms > 0:
		var plural := "" if farms == 1 else "s"
		sentences.append(FARM_LINES[seed_val % FARM_LINES.size()] % [farms, plural])
	else:
		sentences.append(CALM_LINES[seed_val % CALM_LINES.size()])

	if floods > 0:
		var plural := "" if floods == 1 else "s"
		sentences.append(FLOOD_LINES[seed_val % FLOOD_LINES.size()] % [floods, plural])
		if fertile_added > 0:
			sentences.append("New fertile patches (+%d) now brighten the banks." % fertile_added)
	else:
		sentences.append("The banks held safe and dry from source to bend.")

	if capped:
		sentences.append(CAP_LINES[0])

	return {
		"title": "While You Were Away (%s)" % NumberFormat.duration(elapsed),
		"body": " ".join(sentences),
		"flow_text": "+%s Flow" % NumberFormat.compact(flow_gained),
		"silt_text": "+%s Silt" % NumberFormat.compact(silt_gained),
		"flood_text": "%d Flood%s" % [floods, "" if floods == 1 else "s"] if floods > 0 else "Calm Waters",
	}
