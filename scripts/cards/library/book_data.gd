extends RefCounted
## Only the opened book is read. No game code or assets are loaded.
const BASE := "res://assets/books/cards/"
static func read(id: String) -> Dictionary:
	if id.is_empty() or not id.is_valid_identifier():
		return {}
	var path := BASE + id + ".json"
	if not FileAccess.file_exists(path):path = "res://assets/books/intellectual/" + id + ".json"
	if not FileAccess.file_exists(path):
		return {}
	var obj: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not obj is Dictionary or obj.get("id","") != id or not obj.get("chapters") is Array:
		return {}
	for ch in obj.chapters:
		if not ch is Dictionary or not ch.get("pages") is Array or ch.pages.is_empty():
			return {}
	return obj if not obj.chapters.is_empty() else {}

static func make_index(book: Dictionary) -> Array:
	var result := []
	for ch in book.chapters:
		for i in range(ch.pages.size()):
			result.append({"chapter":str(ch.id),"title":str(ch.title),"page":i,"content":ch.pages[i]})
	return result

static func find_page(index: Array, chapter: String, local_page: int = 0) -> int:
	for i in range(index.size()):
		if index[i].chapter == chapter and int(index[i].page) == local_page:
			return i
	return -1
