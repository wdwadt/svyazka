extends RefCounted
## Локализация игры.
##
## Исходный язык — русский: строки в коде написаны по-русски, и это же ключ
## перевода. Для остальных языков в assets/i18n/<код>.json лежит словарь
## «русская строка» → «перевод». Перевод применяется на границе отображения
## (HUD, субтитры, письма), поэтому код и логика остаются русскими.
##
## Кроме точного совпадения есть два запасных пути:
##  1. шаблоны с %-плейсхолдерами: «ВОЛНА %d» → «WAVE %d» (подставляем числа);
##  2. подстановка известных фраз внутрь собранной строки — так переводятся
##     составные подписи вроде «1 СЕРЖАНТ — ник» без правки кода сборки.
##
## Язык хранится в настройках игры (video/lang).

const LANGS := [
	["ru", "РУССКИЙ"],
	["en", "ENGLISH"],
	["es", "ESPAÑOL"],
	["pt", "PORTUGUÊS"],
	["de", "DEUTSCH"],
	["fr", "FRANÇAIS"],
]

const I18N_DIR := "res://assets/i18n/"

static var lang := "ru"
static var table: Dictionary = {}
static var _keys: Array = []        # ключи без плейсхолдеров, длинные первыми
static var _patterns: Array = []    # [RegEx, перевод] для строк с %-плейсхолдерами
static var _cache: Dictionary = {}


## Язык по локали системы; неизвестный — русский.
static func detect_os() -> String:
	var code := OS.get_locale_language().to_lower().substr(0, 2)
	for pair in LANGS:
		if String(pair[0]) == code:
			return code
	return "ru"


static func codes() -> Array:
	var out: Array = []
	for pair in LANGS:
		out.append(String(pair[0]))
	return out


static func name_of(code: String) -> String:
	for pair in LANGS:
		if String(pair[0]) == code:
			return String(pair[1])
	return code.to_upper()


static func lang_name() -> String:
	return name_of(lang)


## Следующий язык по кругу — для кнопки в настройках.
static func next() -> String:
	var list := codes()
	var i := list.find(lang)
	return String(list[(i + 1) % list.size()])


## Загрузить перевод. Возвращает true, если таблица загрузилась.
static func set_lang(code: String) -> bool:
	var c := code.to_lower()
	if c.begins_with("pt"):
		c = "pt"
	if not codes().has(c):
		c = "ru"
	lang = c
	table.clear()
	_keys.clear()
	_patterns.clear()
	_cache.clear()
	if c == "ru":
		return true
	var path := I18N_DIR + c + ".json"
	if not FileAccess.file_exists(path):
		push_warning("L10N: нет файла перевода " + path)
		lang = "ru"
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("L10N: не открылся " + path)
		lang = "ru"
		return false
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		push_warning("L10N: битый JSON в " + path)
		lang = "ru"
		return false
	table = parsed
	_build_index()
	print("L10N: язык ", c, ", строк ", table.size())
	return true


static func _build_index() -> void:
	var plain: Array = []
	for key in table.keys():
		var k := String(key)
		var val := String(table[key])
		if k == "" or val == "":
			continue
		if k.contains("%"):
			var re := RegEx.new()
			re.compile(_pattern_for(k))
			if re.is_valid():
				_patterns.append([re, val, k])
		elif k.strip_edges().length() >= 2:
			plain.append(k)
	plain.sort_custom(func(a, b): return String(a).length() > String(b).length())
	_keys = plain
	# «ДОСТУПНА ВЕРСИЯ %s · %s» должен проверяться раньше «ДОСТУПНА %s · %s»
	_patterns.sort_custom(func(a, b): return String(a[2]).length() > String(b[2]).length())


## Строка шаблона: всё literal, а %-спецификаторы превращаются в (.*).
static func _pattern_for(src: String) -> String:
	var out := "^"
	var i := 0
	while i < src.length():
		var ch := src.substr(i, 1)
		if ch == "%":
			var j := i + 1
			if j < src.length() and src.substr(j, 1) == "%":
				out += "%"
				i = j + 1
				continue
			while j < src.length() and " .-+0123456789".contains(src.substr(j, 1)):
				j += 1
			if j < src.length() and "sdfxXc".contains(src.substr(j, 1)):
				out += "(.+)"
				i = j + 1
				continue
			out += "%"
			i += 1
			continue
		out += _esc(ch)
		i += 1
	return out + "$"


static func _esc(ch: String) -> String:
	return ch.replace("\\", "\\\\").replace(".", "\\.").replace("*", "\\*") \
		.replace("+", "\\+").replace("?", "\\?").replace("(", "\\(") \
		.replace(")", "\\)").replace("[", "\\[").replace("]", "\\]") \
		.replace("{", "\\{").replace("}", "\\}").replace("^", "\\^") \
		.replace("$", "\\$").replace("|", "\\|")


## Подставить захваченные куски в перевод вида «WAVE %d».
static func _fill(template: String, groups: Array) -> String:
	var out := ""
	var i := 0
	var g := 0
	while i < template.length():
		var ch := template.substr(i, 1)
		if ch == "%" and i + 1 < template.length():
			var j := i + 1
			if template.substr(j, 1) == "%":
				out += "%"
				i = j + 1
				continue
			while j < template.length() and " .-+0123456789".contains(template.substr(j, 1)):
				j += 1
			if j < template.length() and "sdfxXc".contains(template.substr(j, 1)):
				out += String(groups[g]) if g < groups.size() else ""
				g += 1
				i = j + 1
				continue
		out += ch
		i += 1
	return out


## Перевести строку. Для русского возвращает как есть.
##
## Многострочные строки — отдельный случай:
##  1. письмо или текст с переносами хранится одной строкой-ключом (в коде
##     он записан как \n, поэтому нормализуем настоящие переносы обратно);
##  2. собранные в коде списки (состав лобби, статистика) переводятся построчно;
##  3. если построчно не вышло — обычный путь по нормализованной строке.
## Маркеры «не переводить»: ник игрока может случайно совпасть с фразой
## словаря, поэтому HUD заворачивает ники в \uE000…\uE001.
const RAW_OPEN := "\uE000"
const RAW_CLOSE := "\uE001"


static func _protect_raw(s: String, store: Array) -> String:
	var out := s
	while true:
		var a := out.find(RAW_OPEN)
		if a < 0:
			break
		var b := out.find(RAW_CLOSE, a)
		if b < 0:
			break
		store.append(out.substr(a + 1, b - a - 1))
		out = out.substr(0, a) + "\u0001" + str(store.size() - 1) + "\u0002" + out.substr(b + 1)
	return out


static func _restore_raw(s: String, store: Array) -> String:
	var out := s
	for i in store.size():
		out = out.replace("\u0001" + str(i) + "\u0002", String(store[i]))
	return out


static func T(s: String) -> String:
	if s == "":
		return s
	var store: Array = []
	var work := _protect_raw(s, store)
	if lang == "ru" or table.is_empty():
		return _restore_raw(work, store)
	var out: String
	if _cache.has(work):
		out = String(_cache[work])
	else:
		out = _translate(work)
		_cache[work] = out
	return _restore_raw(out, store)


static func _translate(s: String) -> String:
	if table.has(s):
		return String(table[s])
	if not s.contains("\n"):
		return _lookup(s)
	var norm := s.replace("\n", "\\n")
	if table.has(norm):
		return String(table[norm]).replace("\\n", "\n")
	var parts := s.split("\n")
	var out: PackedStringArray = []
	var changed := false
	for part in parts:
		var line := _lookup(String(part))
		if line == String(part) and part != "":
			# строки из логов/статистики в ключе могут начинаться с \n
			var with_nl := "\\n" + String(part)
			if table.has(with_nl):
				line = String(table[with_nl]).replace("\\n", "")
		if line != String(part):
			changed = true
		out.append(line)
	if changed:
		return "\n".join(out)
	return _lookup(norm).replace("\\n", "\n")


## Точное совпадение → шаблон с процентами → подстановка фраз.
static func _lookup(s: String) -> String:
	if table.has(s):
		return String(table[s])
	for pair in _patterns:
		var m: RegExMatch = pair[0].search(s)
		if m != null:
			return _substitute(_fill(String(pair[1]), m.get_strings().slice(1)))
	return _substitute(s)


## Составная строка: заменяем известные фразы внутри (роли, цвета, подписи).
## Замена идёт по границам слов: иначе короткий ключ («ВЫ») влезает внутрь
## ника («ВЫШКА» → «YOUШКА») или другого слова.
static func _substitute(s: String) -> String:
	if s == "":
		return s
	var out := s
	for key in _keys:
		var k := String(key)
		if out.contains(k):
			out = _replace_phrase(out, k, String(table[k]))
	return out


static func _replace_phrase(hay: String, needle: String, rep: String) -> String:
	if needle == "":
		return hay
	var edge_start := _is_letter(needle.substr(0, 1))
	var edge_end := _is_letter(needle.substr(needle.length() - 1, 1))
	var out := ""
	var i := 0
	while i + needle.length() <= hay.length():
		var j := hay.find(needle, i)
		if j < 0:
			out += hay.substr(i)
			return out
		var before := "" if j == 0 else hay.substr(j - 1, 1)
		var after := "" if j + needle.length() >= hay.length() else hay.substr(j + needle.length(), 1)
		out += hay.substr(i, j - i)
		var ok_before := (not edge_start) or (not _is_letter(before))
		var ok_after := (not edge_end) or (not _is_letter(after))
		out += rep if ok_before and ok_after else needle
		i = j + needle.length()
	out += hay.substr(i)
	return out


static func _is_letter(ch: String) -> bool:
	if ch == "":
		return false
	var c := ch.unicode_at(0)
	if c >= 0x0410 and c <= 0x044F:
		return true
	if c == 0x0401 or c == 0x0451:
		return true
	if (c >= 65 and c <= 90) or (c >= 97 and c <= 122):
		return true
	return false


## Массовый перевод массива строк (для писем и списков реплик).
static func T_all(lines: Array) -> Array:
	var out: Array = []
	for line in lines:
		out.append(T(String(line)))
	return out
