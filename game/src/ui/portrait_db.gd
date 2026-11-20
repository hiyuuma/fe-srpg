extends RefCounted
## Maps character ids to portrait / bust paths under res://assets/

const BUST := {
	"narrator": "",
	"ren": "res://assets/art-gate/REN_ACADEMY.png",
	"severina": "res://assets/art-gate/SEVERINA_ACADEMY.png",
	"dirk": "res://assets/portraits/DIRK_ACADEMY.png",
	"goran": "res://assets/portraits/GORAN_ACADEMY.png",
	"lydia": "res://assets/portraits/LYDIA_ACADEMY.png",
	"nicholas": "res://assets/portraits/NIKLAS_ACADEMY.png",
	"killian": "res://assets/portraits/KILIAN_ACADEMY.png",
	"mireille": "res://assets/portraits/MIREILLE_ACADEMY.png",
	"emile": "res://assets/portraits/EMIL_ACADEMY.png",
	"sigrid": "res://assets/portraits/SIGRID_ACADEMY.png",
	"kaya": "res://assets/portraits/KAYA_ACADEMY.png",
	"lothar": "res://assets/portraits/LOTHAR_PORTRAIT.png",
}

const BG := {
	"academy_courtyard": "res://assets/art-gate/ACADEMY_BG.png",
	"default": "res://assets/art-gate/ACADEMY_BG.png",
}

static func bust_for(speaker: String) -> String:
	return BUST.get(speaker, "")

static func bg_for(bg_id: String) -> String:
	return BG.get(bg_id, BG["default"])

static func display_name(db: DataDB, id: String) -> String:
	if id == "narrator" or id.is_empty():
		return ""
	var c: Dictionary = db.char_def(id)
	return c.get("name", id)