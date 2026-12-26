extends SceneTree
## Generate acknowledgements from the running Godot build, not from a separate version.
func _init() -> void:
	var f = FileAccess.open("res://assets/Godot-COPYRIGHT.txt",FileAccess.WRITE)
	f.store_string("Godot Engine "+Engine.get_version_info().string+"\n\n")
	f.store_string(Engine.get_license_text()+"\n\n")
	for rec in Engine.get_copyright_info():
		f.store_string(rec.name+"\n")
		for part in rec.parts:
			f.store_string("  "+part.license+"\n")
			for copyright in part.copyright:
				f.store_string("  "+copyright+"\n")
		f.store_string("\n")
	var licenses=Engine.get_license_info()
	for title in licenses:
		f.store_string(title+"\n"+licenses[title]+"\n\n")
	f.close()
	quit()
