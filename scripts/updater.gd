extends Node
## Обновление игры через облако.
##
## Манифест — публичный Google Doc в текстовом виде (`?export=format=txt`),
## там строками лежат версия, id файла на Drive, размер и заметки.
## Сам архив лежит на Drive, качается по прямой ссылке с `confirm=t`.
##
## Windows не даёт перезаписать работающий .exe, поэтому схема такая:
##   1) качаем zip во временную папку рядом с игрой;
##   2) распаковываем в `_update/Svyazka.new.exe`;
##   3) пишем `_update/apply.cfg` — откуда брать и что заменять;
##   4) запускаем `Svyazka.new.exe` и выходим;
##   5) новый экзешник видит, что apply.cfg указывает на него, копирует себя
##      поверх старого и запускает его заново.
##
## Если папка игры только для чтения (Program Files), ничего не ломаем:
## качаем в user:// и говорим человеку, куда смотреть.

signal changed()

const MANIFEST_DOC := "1rfWGar0H0cjAtrfOF5kSOO9r2lpFQ2d3bsciQdpJN_c"
## Бета-канал: тот же формат, отдельный документ. Настройки переключают, какой читать.
const MANIFEST_DOC_BETA := "1qvzdn9GCEANvGhWU2xlzQFAT6H3qW0hGjamVTmv9NqA"
const MANIFEST_URL := "https://docs.google.com/document/d/%s/export?format=txt" % MANIFEST_DOC
const MANIFEST_URL_BETA := "https://docs.google.com/document/d/%s/export?format=txt" % MANIFEST_DOC_BETA
const ZIP_URL := "https://drive.usercontent.google.com/download?id=%s&export=download&confirm=t"

const LOG_PATH := "user://update.log"
const UPDATE_DIR := "_update"
## Имя нового бинарника: на Windows это .exe, на Linux расширения нет.
const NEW_BIN_WIN := "Svyazka.new.exe"
const NEW_BIN_UNIX := "Svyazka.new"
## Без бита запуска ядро откажется стартовать файл: 0o755.
const UNIX_EXEC := 493
const APPLY_CFG := "apply.cfg"
const ZIP_NAME := "update.zip"
const MANIFEST_TIMEOUT := 25.0
## Замерено: первый запрос к Docs-экспорту на холодную — 20-22 с (DNS, TLS,
## цепочка редиректов), повторные 1.5-2.5 с. При таймауте 14 с первый заход
## всегда падал и спасал только повтор.

var current := ""
var latest := ""
var date := ""
var notes := ""
var drive_id := ""
var zip_size := 0
var sha_expected := ""
## Вторая сборка в том же манифесте: у Windows один архив, у Linux другой.
var win_id := ""
var win_size := 0
var win_sha := ""
var linux_id := ""
var linux_size := 0
var linux_sha := ""
var beta := false

var state := "idle"        # idle | checking | uptodate | available | downloading
                           # | unpacking | ready | error
var status := ""
var got := 0
var total := 0
var progress := 0.0
var manual_dir := false     # true — папка игры недоступна, обновим руками

var _manifest_http: HTTPRequest
var _dl_http: HTTPRequest
var _dir := ""
var _zip_path := ""
var _new_exe_path := ""
var _busy := false
var _retried := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_manifest_http = HTTPRequest.new()
	_manifest_http.use_threads = true
	_manifest_http.timeout = MANIFEST_TIMEOUT
	_manifest_http.max_redirects = 6
	_manifest_http.request_completed.connect(_on_manifest_done)
	add_child(_manifest_http)

	_dl_http = HTTPRequest.new()
	_dl_http.use_threads = true
	_dl_http.timeout = 0.0
	_dl_http.max_redirects = 6
	_dl_http.download_chunk_size = 65536
	_dl_http.request_completed.connect(_on_zip_done)
	add_child(_dl_http)


func set_version(v: String) -> void:
	current = v


func is_busy() -> bool:
	return _busy


# ------------------------------------------------------------ манифест ---

func check() -> void:
	if _busy and state == "downloading":
		return
	_busy = true
	_retried = false
	_set_state("checking", "СВЕРЯЕМСЯ С ОБЛАКОМ…")
	_log("check: запрос манифеста, текущая версия %s" % current)
	# именно выбранный канал: раньше здесь стоял стабильный адрес,
	# и переключатель «КАНАЛ: БЕТА» ни на что не влиял
	var err := _manifest_http.request(_manifest_url())
	if err != OK:
		_fail("ОБЛАКО НЕДОСТУПНО (КОД %d)" % err)
		_log("check: request error %d" % err)


## Какой канал читать: стабильный или бета.
func _manifest_url() -> String:
	return MANIFEST_URL_BETA if beta else MANIFEST_URL


func set_beta(on: bool) -> void:
	beta = on


func _on_manifest_done(result: int, code: int, _headers, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_log("check: result=%d code=%d" % [result, code])
		# один повтор: облако иногда отвечает медленно, а связь у игроков разная
		if not _retried:
			_retried = true
			await get_tree().create_timer(0.8).timeout
			if _manifest_http.request(_manifest_url()) == OK:
				return
		# 401/403 — документ-манифест забыли открыть «всем по ссылке»;
		# это не проблема сети, и по тексту ошибки должно быть понятно
		if code == 401 or code == 403:
			_fail("МАНИФЕСТ ЗАКРЫТ ДЛЯ ЧТЕНИЯ (КОД %d)" % code)
		else:
			_fail("ОБЛАКО НЕ ОТВЕТИЛО (КОД %d)" % code)
		return
	var text := body.get_string_from_utf8()
	var m := parse_manifest(text)
	if not m.has("version") or (not m.has("drive_id") and not m.has("linux_drive_id")):
		_log("check: манифест без version/drive_id: " + text.substr(0, 120))
		_log(_diag(text, m))
		_fail("В ОБЛАКЕ ПУСТО ИЛИ НЕ ТОТ ФОРМАТ")
		return
	latest = String(m.get("version", ""))
	# старые ключи — сборка под Windows (совместимость с 1.0.0 и раньше),
	# ключи с префиксом linux_ — вторая платформа в том же манифесте
	win_id = String(m.get("drive_id", ""))
	win_size = int(String(m.get("size", "0")))
	win_sha = String(m.get("sha256", "")).to_lower()
	linux_id = String(m.get("linux_drive_id", ""))
	linux_size = int(String(m.get("linux_size", "0")))
	linux_sha = String(m.get("linux_sha256", "")).to_lower()
	date = String(m.get("date", ""))
	notes = String(m.get("notes", ""))
	var pack := _own_pack()
	if pack.is_empty():
		_log("check: версия %s есть, а архива под %s нет" % [latest, _platform_label()])
		_fail("В ОБЛАКЕ НЕТ АРХИВА ПОД %s — СКАЧАЙ ВРУЧНУЮ" % _platform_label().to_upper())
		return
	drive_id = String(pack["id"])
	zip_size = int(pack["size"])
	sha_expected = String(pack["sha"])
	_log("check: в облаке %s (%s, id %s, %d байт)" % [latest, _platform_label(), drive_id, zip_size])
	_busy = false
	if vcmp(latest, current) > 0:
		_set_state("available", "ДОСТУПНА %s · %s" % [latest, notes.to_upper()])
	else:
		_set_state("uptodate", "УСТАНОВЛЕНА ПОСЛЕДНЯЯ ВЕРСИЯ")


# ---------------------------------------------------------- платформа ---

## Только для автотестов: подменить платформу («» — настоящая).
## Linux-сборку на Windows не запустить, а ветки кода проверить надо.
static var os_override := ""


static func is_windows() -> bool:
	return platform() == "Windows"


static func platform() -> String:
	return os_override if os_override != "" else String(OS.get_name())


static func _platform_label() -> String:
	return platform()


## Бинарник в архиве узнаём по имени: Svyazka.exe — Windows, Svyazka.x86_64 — Linux,
## плюс запасной вариант, если игру переименовали.
static func _is_binary_name(base: String, exe_name: String) -> bool:
	if base == exe_name or base == _default_bin_name():
		return true
	return base.get_slice(".", 0) == "Svyazka"


## Имя файла, в который распаковывается новый бинарник.
static func _new_bin_name() -> String:
	return NEW_BIN_WIN if is_windows() else NEW_BIN_UNIX


## Имя бинарника по умолчанию (если в apply.cfg не записан target).
static func _default_bin_name() -> String:
	return "Svyazka.exe" if is_windows() else "Svyazka.x86_64"


## Какой архив качать: Windows берёт drive_id/size/sha256, остальные — linux_*.
func _own_pack() -> Dictionary:
	if is_windows():
		if win_id == "":
			return {}
		return {"id": win_id, "size": win_size, "sha": win_sha}
	if linux_id == "":
		return {}
	return {"id": linux_id, "size": linux_size, "sha": linux_sha}


## На Linux распакованный файл без бита запуска не стартует — ставим 0755.
static func make_executable(path: String) -> void:
	if is_windows():
		return
	if FileAccess.set_unix_permissions(path, UNIX_EXEC) != OK:
		OS.execute("chmod", ["+x", path])


## Диагностика разбора манифеста (в отладочных режимах).
static func _diag(text: String, m: Dictionary) -> String:
	var codes := []
	for i in mini(8, text.length()):
		codes.append(text.unicode_at(i))
	var keys := []
	for k in m.keys():
		keys.append("<%s>" % String(k))
	return "diag: len=%d codes=%s keys=%s" % [text.length(), str(codes), str(keys)]


## Разбор манифеста: строки `ключ=значение`, BOM и CRLF допускаются.
static func parse_manifest(text: String) -> Dictionary:
	var out := {}
	# BOM и возвраты каретки убираем целиком: Google отдаёт текст с BOM и CRLF,
	# и полагаться на то, что strip_edges() съест BOM, не стоит.
	var clean := text.replace("\ufeff", "").replace("\r", "")
	for raw in clean.split("\n", false):
		var line := String(raw).strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		var eq := line.find("=")
		if eq <= 0:
			continue
		var key := line.substr(0, eq).strip_edges().to_lower()
		var val := line.substr(eq + 1).strip_edges()
		out[key] = val
	return out


## Сравнение версий вида «0.10.1»: -1 меньше, 0 равно, 1 больше.
static func vcmp(a: String, b: String) -> int:
	var pa := _vparts(a)
	var pb := _vparts(b)
	var n: int = maxi(pa.size(), pb.size())
	for i in n:
		var x: int = pa[i] if i < pa.size() else 0
		var y: int = pb[i] if i < pb.size() else 0
		if x != y:
			return 1 if x > y else -1
	return 0


static func _vparts(v: String) -> Array:
	var out := []
	for chunk in v.strip_edges().split("."):
		var digits := ""
		for ch in String(chunk):
			if ch >= "0" and ch <= "9":
				digits += ch
			else:
				break
		out.append(int(digits) if digits != "" else 0)
	return out


# ------------------------------------------------------------ загрузка ---

func download() -> void:
	if state != "available":
		return
	if drive_id == "":
		_fail("НЕТ ССЫЛКИ В МАНИФЕСТЕ")
		return
	_prepare_dirs()
	if _dir == "":
		_fail("НЕ УДАЛОСЬ СОЗДАТЬ ПАПКУ ОБНОВЛЕНИЯ")
		return
	got = 0
	total = zip_size
	progress = 0.0
	_busy = true
	_dl_http.download_file = _zip_path
	_set_state("downloading", "СКАЧИВАЕМ… 0%")
	var url := ZIP_URL % drive_id
	_log("download: %s -> %s" % [url, _zip_path])
	var err := _dl_http.request(url)
	if err != OK:
		_log("download: request error %d" % err)
		_fail("НЕ СТАРТОВАЛО СКАЧИВАНИЕ (КОД %d)" % err)


func _prepare_dirs() -> void:
	# рядом с игрой — лучший вариант, тогда перезапуск сделает всё сам
	var base := OS.get_executable_path().get_base_dir()
	var cand := base.path_join(UPDATE_DIR)
	if _dir_writable(cand):
		_dir = cand
		manual_dir = false
	else:
		var fallback := ProjectSettings.globalize_path("user://").path_join(UPDATE_DIR)
		DirAccess.make_dir_recursive_absolute(fallback)
		_dir = fallback if _dir_writable(fallback) else ""
		manual_dir = true
	if _dir == "":
		return
	_zip_path = _dir.path_join(ZIP_NAME)
	_new_exe_path = _dir.path_join(_new_bin_name())


func _dir_writable(path: String) -> bool:
	if DirAccess.make_dir_recursive_absolute(path) != OK and not DirAccess.dir_exists_absolute(path):
		return false
	var probe := path.path_join(".probe")
	var f := FileAccess.open(probe, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string("ok")
	f.close()
	DirAccess.remove_absolute(probe)
	return true


func _process(_delta: float) -> void:
	if state != "downloading":
		return
	got = _dl_http.get_downloaded_bytes()
	var header_total := _dl_http.get_body_size()
	if header_total > 0:
		total = header_total
	if total > 0:
		progress = clampf(float(got) / float(total), 0.0, 1.0)
	else:
		progress = 0.0
	status = "СКАЧИВАЕМ %d%% · %.1f ИЗ %.1f МБ" % [int(progress * 100.0), float(got) / 1048576.0,
		float(total) / 1048576.0 if total > 0 else 0.0]
	changed.emit()


func _on_zip_done(result: int, code: int, _headers, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_log("download: result=%d code=%d" % [result, code])
		_fail("СКАЧИВАНИЕ СОРВАЛОСЬ (КОД %d)" % code)
		return
	# HTTPRequest дописывает файл сам; при коротком ответе Godot отдаст то, что успел
	var f := FileAccess.open(_zip_path, FileAccess.READ)
	var real_size := 0
	if f != null:
		real_size = f.get_length()
		f.close()
	_log("download: готово, %d байт (ждали %d)" % [real_size, total])
	if real_size < 1024:
		_fail("ПРИШЁЛ ПУСТОЙ ФАЙЛ")
		return
	if total > 0 and real_size < total - 4096:
		_fail("СКАЧАЛОСЬ НЕ ПОЛНОСТЬЮ")
		return
	# sha256 из манифеста: ловим подмену и битую загрузку, а не «повезло/не повезло»
	if sha_expected != "":
		var real_sha := FileAccess.get_sha256(_zip_path).to_lower()
		if real_sha != sha_expected:
			_log("download: sha256 не совпал: ждали %s, получили %s" % [sha_expected, real_sha])
			DirAccess.remove_absolute(ProjectSettings.globalize_path(_zip_path))
			_fail("АРХИВ НЕ СОШЁЛСЯ ПО КОНТРОЛЬНОЙ СУММЕ")
			return
		_log("download: sha256 совпал")
	_unpack()


# ----------------------------------------------------------- распаковка ---

func _unpack() -> void:
	_set_state("unpacking", "РАСПАКОВЫВАЕМ АРХИВ…")
	var zr := ZIPReader.new()
	var err := zr.open(_zip_path)
	if err != OK:
		_log("unpack: ZIPReader.open error %d" % err)
		_fail("АРХИВ ПОВРЕЖДЁН")
		return
	var target_dir := OS.get_executable_path().get_base_dir() if not manual_dir else _dir
	var exe_name := OS.get_executable_path().get_file()
	var unpacked := 0
	for entry in zr.get_files():
		var name := String(entry)
		if name.ends_with("/") or name.contains(".."):
			continue
		var data := zr.read_file(name)
		if data.size() == 0:
			continue
		var base := name.get_file()
		if base == "":
			continue
		var dst := ""
		if _is_binary_name(base, exe_name):
			dst = _new_exe_path
		else:
			dst = target_dir.path_join(base)
		var f := FileAccess.open(dst, FileAccess.WRITE)
		if f == null:
			_log("unpack: не пишется %s (код %d)" % [dst, FileAccess.get_open_error()])
			if dst == _new_exe_path:
				zr.close()
				_fail("НЕ УДАЛОСЬ ЗАПИСАТЬ НОВЫЙ БИНАРНИК")
				return
			continue
		f.store_buffer(data)
		f.close()
		if dst == _new_exe_path:
			make_executable(dst)
		unpacked += 1
	zr.close()
	DirAccess.remove_absolute(_zip_path)
	_log("unpack: файлов %d, новый бинарник %s" % [unpacked, _new_exe_path])
	if not FileAccess.file_exists(_new_exe_path):
		_fail("В АРХИВЕ НЕТ БИНАРНИКА")
		return
	_write_apply_cfg()
	_busy = false
	if manual_dir:
		_set_state("ready", "СКАЧАНО В ПОЛЬЗОВАТЕЛЬСКУЮ ПАПКУ · НУЖНА РУЧНАЯ ЗАМЕНА")
	else:
		_set_state("ready", "ОБНОВЛЕНИЕ ГОТОВО · НУЖЕН ПЕРЕЗАПУСК")


func _write_apply_cfg() -> void:
	var cf := ConfigFile.new()
	cf.set_value("apply", "target", OS.get_executable_path())
	cf.set_value("apply", "source", _new_exe_path)
	cf.set_value("apply", "version", latest)
	cf.set_value("apply", "dir", _dir)
	cf.set_value("apply", "manual", manual_dir)
	cf.save(_dir.path_join(APPLY_CFG))


# ------------------------------------------------------------ перезапуск ---

## Запускает новый бинарник, который сам заменит старый. Возвращает true, если ушло.
func restart_to_apply() -> bool:
	if manual_dir:
		# папка игры только для чтения: копирование всё равно не пройдёт
		OS.shell_open(_dir)
		_set_state("ready", "РУЧНАЯ ЗАМЕНА · ПАПКА " + _dir)
		return false
	if not FileAccess.file_exists(_new_exe_path):
		_fail("НОВЫЙ БИНАРНИК ПРОПАЛ")
		return false
	var pid := OS.create_process(_new_exe_path, [])
	_log("restart: запустили %s -> pid %d" % [_new_exe_path, pid])
	if pid <= 0:
		_fail("НЕ ЗАПУСТИЛСЯ НОВЫЙ БИНАРНИК")
		return false
	return true


## Вызывается при старте ДО всего остального. true — процесс занят обновлением
## и обычную игру запускать не надо.
static func apply_pending() -> bool:
	var base := OS.get_executable_path().get_base_dir()
	# apply.cfg ищем рядом, на уровень выше и в пользовательской папке
	# (ручной режим: игра в Program Files кладёт обновление в user://_update)
	var dirs := _search_dirs()
	for d in dirs:
		var cfg_path := String(d).path_join(APPLY_CFG)
		if not FileAccess.file_exists(cfg_path):
			continue
		var cf := ConfigFile.new()
		if cf.load(cfg_path) != OK:
			continue
		var target := String(cf.get_value("apply", "target", ""))
		var source := String(cf.get_value("apply", "source", ""))
		var version := String(cf.get_value("apply", "version", ""))
		var manual := bool(cf.get_value("apply", "manual", false))
		if source == "" or not FileAccess.file_exists(source):
			DirAccess.remove_absolute(cfg_path)
			continue
		# ручная замена: сами ничего не трогаем, игра запускается как обычно
		if manual:
			continue
		_log("apply: exe=%s source=%s" % [OS.get_executable_path(), source])
		if not _same_path(source, OS.get_executable_path()):
			continue  # запущен обычный экзешник, обновление ждёт перезапуска
		if _replace_and_relaunch(source, target, base, cfg_path, version):
			return true
		# подмена не удалась: cfg и новый бинарник убираем, игру не закрываем
		_log("apply: подмена не удалась, остаёмся на старой версии")
		DirAccess.remove_absolute(cfg_path)
		if FileAccess.file_exists(source) and not _same_path(source, OS.get_executable_path()):
			DirAccess.remove_absolute(source)
		return false
	return false


## Где искать apply.cfg: рядом с игрой, на уровень выше и в user://_update.
static func _search_dirs() -> Array:
	var base := OS.get_executable_path().get_base_dir()
	var user_dir := ProjectSettings.globalize_path("user://").path_join(UPDATE_DIR)
	return [base, base.get_base_dir(), user_dir]


## Сравнение путей: в Windows регистр и слэши не важны, в Linux путь
## регистрозависимый — иначе /home/Я and /home/я склеятся в один.
static func _same_path(a: String, b: String) -> bool:
	var pa := a.replace("\\", "/").simplify_path()
	var pb := b.replace("\\", "/").simplify_path()
	if is_windows():
		return pa.to_lower() == pb.to_lower()
	return pa == pb


static func _replace_and_relaunch(source: String, target: String, dir: String, cfg_path: String,
		version: String) -> bool:
	_log("apply: %s -> %s (версия %s)" % [source, target, version])
	if target == "":
		target = dir.get_base_dir().path_join(_default_bin_name())
	var ok := false
	if not is_windows():
		# Linux: rename атомарно подменяет файл и не спотыкается о запущенный
		# процесс — ядро держит старый inode, пока тот работает
		ok = DirAccess.rename_absolute(source, target) == OK
	if not ok:
		for i in 40:  # Windows: ждём, пока старый процесс отпустит файл
			if DirAccess.copy_absolute(source, target) == OK:
				ok = true
				break
			OS.delay_msec(250)
	if not ok:
		OS.delay_msec(1200)
		if DirAccess.copy_absolute(source, target) == OK:
			ok = true
	if ok:
		make_executable(target)
		DirAccess.remove_absolute(cfg_path)
		# исходный новый бинарник больше не нужен: он скопирован на место.
		# Windows не даст удалить запущенный образ — тогда уберём при следующем
		# старте в cleanup_after_apply().
		if not _same_path(source, target) and FileAccess.file_exists(source):
			DirAccess.remove_absolute(source)
		OS.create_process(target, [])
	OS.delay_msec(400)
	return ok


## Чистка после успешной замены: убираем новый экзешник и старый zip.
static func cleanup_after_apply(current_version: String) -> void:
	var me := OS.get_executable_path()
	for d in _search_dirs():
		var dir := String(d)
		var cfg_path := dir.path_join(APPLY_CFG)
		if FileAccess.file_exists(cfg_path):
			var cf := ConfigFile.new()
			if cf.load(cfg_path) != OK:
				continue
			var version := String(cf.get_value("apply", "version", ""))
			# ждёт перезапуска более новой версии — не трогаем
			if version != "" and vcmp(version, current_version) > 0:
				continue
			DirAccess.remove_absolute(cfg_path)
			_log("cleanup: убрал старый apply.cfg (%s)" % version)
			var new_exe := String(cf.get_value("apply", "source", ""))
			if new_exe != "" and not _same_path(new_exe, me) and FileAccess.file_exists(new_exe):
				DirAccess.remove_absolute(new_exe)
		var zip := dir.path_join(ZIP_NAME)
		if FileAccess.file_exists(zip):
			DirAccess.remove_absolute(zip)
		# новый бинарник, оставшийся от прошлой замены (Windows не дал удалить
		# запущенный образ) — убираем всё, что не текущий exe
		var da := DirAccess.open(dir)
		if da == null:
			continue
		for name in da.get_files():
			var fn := String(name)
			if fn.contains(".new.") and not _same_path(dir.path_join(fn), me):
				DirAccess.remove_absolute(dir.path_join(fn))
				_log("cleanup: убрал " + fn)


## Есть ли уже готовое (скачанное) обновление, ждущее перезапуска.
static func pending() -> Dictionary:
	for d in _search_dirs():
		var cfg_path := String(d).path_join(APPLY_CFG)
		if not FileAccess.file_exists(cfg_path):
			continue
		var cf := ConfigFile.new()
		if cf.load(cfg_path) != OK:
			continue
		var source := String(cf.get_value("apply", "source", ""))
		if source == "" or not FileAccess.file_exists(source):
			continue
		if _same_path(source, OS.get_executable_path()):
			continue
		return {"version": String(cf.get_value("apply", "version", "")), "source": source,
			"manual": bool(cf.get_value("apply", "manual", false))}
	return {}


# --------------------------------------------------------------- общее ---

## Подхватить обновление, скачанное в прошлый раз: остаётся только перезапуск.
func resume_pending() -> void:
	var p := pending()
	if p.is_empty():
		return
	latest = String(p.get("version", ""))
	_new_exe_path = String(p.get("source", ""))
	_dir = _new_exe_path.get_base_dir()
	manual_dir = bool(p.get("manual", false))
	_busy = false
	if manual_dir:
		_log("resume: версия %s скачана, нужна ручная замена" % latest)
		_set_state("ready", "СКАЧАНО В ПОЛЬЗОВАТЕЛЬСКУЮ ПАПКУ · НУЖНА РУЧНАЯ ЗАМЕНА")
	else:
		_log("resume: ждёт перезапуска, версия %s" % latest)
		_set_state("ready", "ОБНОВЛЕНИЕ УЖЕ СКАЧАНО · НУЖЕН ПЕРЕЗАПУСК")


func _set_state(s: String, text: String) -> void:
	state = s
	status = text
	changed.emit()


func _fail(text: String) -> void:
	_busy = false
	progress = 0.0
	_log("error: " + text)
	_set_state("error", text)


static func _log(line: String) -> void:
	print("UPDATE ", line)
	var stamp := Time.get_datetime_string_from_system(false, true)
	var f := FileAccess.open(LOG_PATH, FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line("[%s] %s" % [stamp, line])
	f.close()
