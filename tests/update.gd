extends "res://tests/play.gd"
## Actualización completa contra un servidor de mentira en esta misma PC.
## godot --headless --path . -s tests/update.gd
const PORT := 47951
var srv := TCPServer.new()
var pages := {} # ruta -> [código, cuerpo]
var open_conns := []

func _serve() -> void:
	while srv.is_connection_available(): open_conns.append(srv.take_connection())
	for c: StreamPeerTCP in open_conns.duplicate():
		c.poll()
		if c.get_available_bytes() <= 0: continue
		var path := c.get_utf8_string(c.get_available_bytes()).split(" ")[1]
		var r: Array = pages.get(path, [404, PackedByteArray()])
		c.put_data(("HTTP/1.1 %d X\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % [r[0], r[1].size()]).to_utf8_buffer())
		c.put_data(r[1])
		open_conns.erase(c)

func wait(cond: Callable, secs: float) -> bool:
	for i in int(secs * 20):
		if cond.call(): return true
		await create_timer(0.05).timeout
	return cond.call()

func release(tag: String, sha: String, size: int) -> Dictionary:
	return {"tag_name": tag, "body": "Torneo de 4 a 6 autos.", "draft": false, "prerelease": false, "assets": [
		{"name": "notas.txt", "browser_download_url": Update.files + "n.txt", "size": 3, "digest": "sha256:" + "0".repeat(64)},
		{"name": "TallerYPicada.zip", "browser_download_url": Update.files + "j.zip", "size": size, "digest": "sha256:" + sha}]}

func put(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()

func run() -> void:
	var u := Update
	# Versiones
	ok(u.newer("v0.10.0", "0.9.9") and u.newer("1.0", "0.9.0") and not u.newer("v0.9.0", "0.9.0") and not u.newer("0.9", "0.9.0") and not u.newer("0.8.0", "0.9.0"), "compara versiones")
	ok(not u.newer("torneo", "0.9.0") and not u.newer("v1.x", "0.9.0") and not u.newer("", "0.9.0"), "una etiqueta rara no cuenta")
	# Respuestas raras
	var h := "a".repeat(64)
	ok(u.read(release("v99.0", h, 9), "0.9.0").get("version") == "99.0", "lee la respuesta")
	var bad := release("v99.0", h, 9)
	bad["assets"][1]["browser_download_url"] = "https://otro.sitio/j.zip"
	ok(u.read(bad, "0.9.0").is_empty(), "no baja de otro sitio")
	ok(u.read(release("v99.0", "", 9), "0.9.0").is_empty() and u.read(null, "0.9.0").is_empty() and u.read({"tag_name": "v99", "assets": 3}, "0.9.0").is_empty(), "respuesta incompleta")
	# Una carpeta con el juego "instalado"
	var dir := ProjectSettings.globalize_path("user://prueba_actualizar")
	DirAccess.make_dir_recursive_absolute(dir)
	u.exe = dir + "/Juego.exe"
	var fresh := dir + "/Juego" + u.NEW
	put(u.exe, "MZ viejo")
	var z := ZIPPacker.new()
	z.open(dir + "/j.zip")
	z.start_file("TallerYPicada.exe")
	z.write_file("MZ nuevo".to_utf8_buffer())
	z.close_file()
	z.close()
	var zip := FileAccess.get_file_as_bytes(dir + "/j.zip")
	var sha := FileAccess.get_sha256(dir + "/j.zip")
	srv.listen(PORT, "127.0.0.1")
	process_frame.connect(_serve)
	u.api = "http://127.0.0.1:%d/ultima" % PORT
	u.files = "http://127.0.0.1:%d/" % PORT
	Career.path = "user://prueba_actualizar.json"
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	var up: Update = main.update
	# Sin nada publicado, callado
	up.check()
	await up.checked
	ok(up.found.is_empty() and up._over == null, "sin versiones publicadas no molesta")
	# Aparece una nueva mientras está en el taller: espera al menú
	pages["/ultima"] = [200, JSON.stringify(release("v99.0.1", sha, zip.size())).to_utf8_buffer()]
	main.career = Career.fresh_running()
	main.show_garage()
	up.check()
	await up.checked
	await frames(2)
	ok(up.found.get("version") == "99.0.1" and up._over == null, "no interrumpe el taller")
	main.show_menu()
	await frames(2)
	ok(is_instance_valid(up._over), "avisa en el menú")
	ok(await press("Ahora no"), "se puede dejar para después")
	await frames(2)
	main.show_menu()
	await frames(2)
	ok(not is_instance_valid(up._over), "no insiste")
	ok(await press("Actualizar a la versión 99.0.1") and is_instance_valid(up._over), "queda el botón en el menú")
	# Archivo dañado
	pages["/j.zip"] = [200, "basura".to_utf8_buffer()]
	up.start()
	ok(await wait(func(): return not up.busy, 10), "termina")
	ok(not FileAccess.file_exists(fresh) and not FileAccess.file_exists(u.ZIP) and FileAccess.get_file_as_string(u.exe) == "MZ viejo", "archivo dañado: no toca nada")
	# Se corta
	pages.erase("/j.zip")
	up.start()
	ok(await wait(func(): return not up.busy, 10) and not FileAccess.file_exists(fresh), "descarga cortada: no toca nada")
	# Cancelar
	up.start()
	up._cancel()
	ok(not up.busy and not FileAccess.file_exists(fresh), "cancelar limpia")
	# Bien: queda la versión nueva al lado, lista para abrirse
	ok(u.unpack(dir + "/j.zip", sha, fresh) == "" and FileAccess.get_file_as_string(fresh) == "MZ nuevo", "saca el programa del zip")
	# Reemplazo
	ok(u.target(PackedStringArray([u.ARG, u.exe]), fresh) == u.exe, "la copia nueva sabe a quién reemplaza")
	ok(u.target(PackedStringArray([u.ARG, "/otro/Juego.exe"]), fresh) == "" and u.target(PackedStringArray(), u.exe) == "", "y no pisa otra cosa")
	ok(u.replace(fresh, u.exe) == "" and FileAccess.get_file_as_string(u.exe) == "MZ nuevo", "reemplaza")
	up.tidy()
	ok(Array(DirAccess.get_files_at(dir)) == ["Juego.exe", "j.zip"], "no deja restos: %s" % [DirAccess.get_files_at(dir)])
	ok(u.replace(dir + "/falta.exe", u.exe) != "" and FileAccess.get_file_as_string(u.exe) == "MZ nuevo", "si falla, vuelve la de antes")
	for f in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir + "/" + f)
	DirAccess.remove_absolute(dir)
	print("%d fallas" % fails)
	quit(1 if fails else 0)
