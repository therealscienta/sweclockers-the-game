# res://scripts/csv_table.gd
class_name CsvTable
extends RefCounted
## Reads a header-row CSV from res:// into one Dictionary per row. Every value stays a String.


static func rows(path: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Cannot open %s (error %d)" % [path, FileAccess.get_open_error()])
		return out
	var header := file.get_csv_line()
	while not file.eof_reached():
		var line := file.get_csv_line()
		if line.size() < header.size():  # blank line at the end of the file
			continue
		var row := {}
		for i in header.size():
			row[header[i]] = line[i]
		out.append(row)
	return out
