extends RefCounted
# r2b: caminho de arquivo para carregar em tempo de execução (GLTFDocument, Image.load_from_file). No editor e nas
# provas, o caminho absoluto da pasta do projeto; num jogo exportado (PC ou web), o próprio res:// dentro do pacote.
static func gp(p: String) -> String:
	if OS.has_feature("template"):
		return p
	return ProjectSettings.globalize_path(p)
