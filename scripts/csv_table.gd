# res://scripts/csv_table.gd
class_name CsvTable
extends RefCounted
## Reads a header-row CSV from res:// into one Dictionary per row. Every value stays a String.


## A row shorter than the header is kept with its missing last columns empty, so a file can gain an optional column without every
## row naming it (a row of one empty field is a blank line and is dropped). With `pad` false a short row is dropped as well.
static func rows(path: String, pad := true) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Cannot open %s (error %d)" % [path, FileAccess.get_open_error()])
		return out
	var header := file.get_csv_line()
	while not file.eof_reached():
		var line := file.get_csv_line()
		if line.size() < header.size() and not (pad and line.size() > 1):  # blank line at the end of the file
			continue
		var row := {}
		for i in header.size():
			row[header[i]] = line[i] if i < line.size() else ""
		out.append(row)
	return out
