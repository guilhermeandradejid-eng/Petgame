extends SceneTree
# Refaz o cache do terreno da Fase (res://fase/cache/terreno.res): campo de distância, altura, blocos de malha do
# chão, espalho das peças, mapa do chão e gramados. Suba VERSAO em fase/dados.gd antes e commite o .res junto.
# Rode COM render (o renderizador dummy do --headless não guarda as malhas dos blocos):
#   xvfb-run -a godot --path projeto-coop/demo-v3 --rendering-driver opengl3 -s res://fase/gerar_cache.gd
# Opcional, depois de "--": mapa=/caminho/mapa.png salva o mapa do chão (RGBA) para conferir.
func _init() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("gerar_cache: rode sem --headless (as malhas dos blocos sairiam vazias)")
		quit(1)
		return
	var T = load("res://fase/terreno.gd").new()
	var t0 := Time.get_ticks_msec()
	T.gerar()
	print("FASE terreno gerado em %d ms (%d blocos)" % [Time.get_ticks_msec() - t0, T.blocos.size()])
	T.salvar("res://fase/cache/terreno.res")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("mapa="):
			var img := Image.create_from_data(T.nx, T.nz, false, Image.FORMAT_RGBA8, T.mapa)
			img.save_png(a.substr(5))
			print("FASE mapa salvo em ", a.substr(5))
	quit()
