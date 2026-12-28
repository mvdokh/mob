extends SceneTree
## Writes the license notices that have to come with anything made with Godot.
## Usage: godot --headless --path . -s tools/licenses.gd -- <file>


func _initialize() -> void:
	var text := "Mob is made with Godot Engine %s.\n\nGODOT ENGINE LICENSE\n\n%s\n\nTHIRD-PARTY PARTS OF GODOT ENGINE\n" % [
		Engine.get_version_info().string, Engine.get_license_text()]
	for part: Dictionary in Engine.get_copyright_info():
		text += "\n%s\n" % part.name
		for piece: Dictionary in part.parts:
			for holder: String in piece.copyright:
				text += "  (c) %s\n" % holder
			text += "  License: %s\n" % piece.license
	var licenses := Engine.get_license_info()
	for title: String in licenses:
		text += "\n\n%s\n%s\n\n%s" % ["-".repeat(70), title, licenses[title]]
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	file.store_string(text)
	file.close()
	quit()
