extends AutoworkTest

const EPSILON := 0.0001

func before_all():
	assert_true(ClassDB.class_exists("CSV"))
	assert_true(ClassDB.class_exists("DSVImporter"))
	assert_true(ClassDB.class_exists("DSVExporter"))
	assert_true(ClassDB.class_exists("CSVImporter"))
	assert_true(ClassDB.class_exists("CSVExporter"))

func test_dsv_importer_parses_rfc_records():
	var rows = DSVImporter.import_string("aaa,\"b\r\nbb\",ccc\r\nxxx,\"y, yy\",zzz\r\n")
	assert_eq(rows.size(), 2)
	assert_eq(rows[0], PackedStringArray(["aaa", "b\r\nbb", "ccc"]))
	assert_eq(rows[1], PackedStringArray(["xxx", "y, yy", "zzz"]))

func test_dsv_importer_handles_escaped_quotes_and_line_endings():
	var quoted = DSVImporter.import_string("\"aaa\",\"b\"\"bb\",\"ccc\"")
	assert_eq(quoted.size(), 1)
	assert_eq(quoted[0], PackedStringArray(["aaa", "b\"bb", "ccc"]))

	var lf = DSVImporter.import_string("a,b\nc,d\n")
	assert_eq(lf.size(), 2)
	assert_eq(lf[1], PackedStringArray(["c", "d"]))

	var cr = DSVImporter.import_string("a,b\rc,d\r")
	assert_eq(cr.size(), 2)
	assert_eq(cr[1], PackedStringArray(["c", "d"]))

func test_dsv_importer_rejects_invalid_input():
	assert_eq(DSVImporter.import_string("a,b", "").size(), 0)
	assert_eq(DSVImporter.import_string("a,b", "::").size(), 0)
	assert_eq(DSVImporter.import_string("a,b", "\"").size(), 0)
	assert_eq(DSVImporter.import_string("a,b,c\r\n1,2\r\n").size(), 0)

func test_dsv_importer_parser_options():
	var options = {
		"trim_fields": true,
		"skip_empty_rows": true,
		"comment_prefixes": PackedStringArray(["#", "//"]),
	}
	var rows = DSVImporter.import_string("# skip\r\n a , b \r\n\r\n// skip too\r\n", ",", options)
	assert_eq(rows.size(), 1)
	assert_eq(rows[0], PackedStringArray(["a", "b"]))

func test_dsv_importer_row_length_modes():
	var pad_short = { "row_length_mode": "pad_short" }
	var rows = DSVImporter.import_string("a,b,c\r\n1,2\r\n", ",", pad_short)
	assert_eq(rows.size(), 2)
	assert_eq(rows[1], PackedStringArray(["1", "2", ""]))

	assert_eq(DSVImporter.import_string("a,b\r\n1,2,3\r\n", ",", pad_short).size(), 0)

	var truncate = { "row_length_mode": "pad_or_truncate" }
	rows = DSVImporter.import_string("a,b\r\n1,2,3\r\n4\r\n", ",", truncate)
	assert_eq(rows.size(), 3)
	assert_eq(rows[1], PackedStringArray(["1", "2"]))
	assert_eq(rows[2], PackedStringArray(["4", ""]))

	var jagged = { "row_length_mode": "jagged" }
	rows = DSVImporter.import_string("a,b\r\n1,2,3\r\n", ",", jagged)
	assert_eq(rows.size(), 2)
	assert_eq(rows[1], PackedStringArray(["1", "2", "3"]))

func test_dsv_importer_and_exporter_files():
	var source_path = "user://dotcsv_source.csv"
	var output_path = "user://dotcsv_output.csv"

	var source = FileAccess.open(source_path, FileAccess.WRITE)
	assert_not_null(source)
	source.store_string("name,quote\r\nBlazium,\"Hello, CSV\"\r\n")
	source.close()

	var dsv_importer = DSVImporter.new()
	var imported = dsv_importer.call("import", source_path, ",")
	assert_eq(imported.size(), 2)
	assert_eq(imported[1], PackedStringArray(["Blazium", "Hello, CSV"]))

	var dsv_exporter = DSVExporter.new()
	var exported = dsv_exporter.call("export", imported, output_path, ",")
	assert_true(exported)

	var output = FileAccess.open(output_path, FileAccess.READ)
	assert_not_null(output)
	assert_eq(output.get_as_text(), "name,quote\r\nBlazium,\"Hello, CSV\"\r\n")
	output.close()

func test_dsv_exporter_quotes_and_pads_rows():
	var rows = [
		PackedStringArray(["aaa", "b\r\nbb", "ccc"]),
		PackedStringArray(["xxx", "y, yy"]),
	]

	assert_eq(DSVExporter.export_string(rows), "aaa,\"b\r\nbb\",ccc\r\nxxx,\"y, yy\",\r\n")

func test_csv_importer_converts_variants():
	var rows = CSVImporter.import_string("10,true,0.3,,#00ff00,\"Vector2(1, 2)\",\"[1, 2]\",\"{\"\"a\"\": 1}\"\r\n")
	assert_eq(rows.size(), 1)

	var row = rows[0]
	assert_eq(row[0], 10)
	assert_eq(row[1], true)
	assert_almost_eq(row[2], 0.3, EPSILON)
	assert_eq(row[3], null)
	assert_eq(row[4], Color.html("#00ff00"))
	assert_eq(row[5], Vector2(1, 2))
	assert_eq(row[6], [1, 2])
	assert_eq(row[7], {"a": 1})

func test_csv_importer_headers_and_column_unification():
	var rows = CSVImporter.import_string_with_headers("name,enabled,count\r\nBlazium,true,1\r\nEngine,false,2.5\r\n")
	assert_eq(rows.size(), 2)
	assert_eq(String(rows[0]["name"]), "Blazium")
	assert_true(rows[0]["enabled"])
	assert_eq(typeof(rows[0]["count"]), TYPE_FLOAT)
	assert_almost_eq(rows[0]["count"], 1.0, EPSILON)
	assert_almost_eq(rows[1]["count"], 2.5, EPSILON)

	var mixed = CSVImporter.import_string("1\r\nhello\r\n")
	assert_eq(typeof(mixed[0][0]), TYPE_STRING)
	assert_eq(mixed[0][0], "1")
	assert_eq(mixed[1][0], "hello")

func test_csv_importer_can_disable_column_unification():
	var rows = CSVImporter.import_string("1\r\nhello\r\n", ",", false)
	assert_eq(typeof(rows[0][0]), TYPE_INT)
	assert_eq(typeof(rows[1][0]), TYPE_STRING)
	assert_eq(rows[0][0], 1)
	assert_eq(rows[1][0], "hello")

func test_csv_importer_custom_typed_values():
	var options = {
		"null_values": PackedStringArray(["NULL", "nil"]),
		"true_values": PackedStringArray(["yes", "on"]),
		"false_values": PackedStringArray(["no", "off"]),
	}
	var rows = CSVImporter.import_string("NULL,yes,no,nil,on,off\r\n", ",", false, options)
	assert_eq(rows.size(), 1)
	assert_eq(rows[0][0], null)
	assert_eq(rows[0][1], true)
	assert_eq(rows[0][2], false)
	assert_eq(rows[0][3], null)
	assert_eq(rows[0][4], true)
	assert_eq(rows[0][5], false)

func test_csv_importer_files_and_custom_delimiters():
	var path = "user://dotcsv_import.tsv"
	var file = FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file)
	file.store_string("name\tcount\r\nBlazium\t3\r\n")
	file.close()

	var rows = CSVImporter.import_with_headers(path, "\t")
	assert_eq(rows.size(), 1)
	assert_eq(String(rows[0]["name"]), "Blazium")
	assert_eq(rows[0]["count"], 3)

func test_csv_exporter_typed_rows_and_roundtrip():
	var rows = [
		[10, true, 0.3, null, "hello, world"],
		[Vector2(1, 2), Color.RED],
	]

	var text = CSVExporter.export_string(rows)
	assert_true(text.contains("10,true,0.3,,\"hello, world\""))
	assert_true(text.contains("\"Vector2(1, 2)\""))

	var roundtrip = CSVImporter.import_string(text, ",", false)
	assert_eq(roundtrip[0][0], 10)
	assert_eq(roundtrip[0][1], true)
	assert_eq(roundtrip[0][3], null)
	assert_eq(roundtrip[0][4], "hello, world")
	assert_eq(roundtrip[1][0], Vector2(1, 2))

func test_csv_exporter_headers_and_disjoint_keys():
	var rows = [
		{"name": "Blazium", "enabled": true},
		{"count": 3, "name": "Engine"},
	]

	var text = CSVExporter.export_string_with_headers(rows)
	assert_true(text.begins_with("name,enabled,count\r\n"))
	assert_true(text.contains("Blazium,true,\r\n"))
	assert_true(text.contains("Engine,,3\r\n"))

func test_csv_exporter_color_hex_options():
	assert_eq(CSVExporter.stringify(Color.RED, true, false), "#ff0000")
	assert_eq(CSVExporter.stringify(Color(1, 0, 0, 0.5), true, true), "#ff000080")

	var colors = PackedColorArray([Color.WHITE, Color.BLACK])
	assert_eq(CSVExporter.stringify(colors, true, false), "PackedColorArray(#ffffff,#000000)")

func test_csv_exporter_file_output():
	var path = "user://dotcsv_export.csv"
	var csv_exporter = CSVExporter.new()
	var ok = csv_exporter.call("export", [[1, "two"]], path, ",", false, false)
	assert_true(ok)

	var file = FileAccess.open(path, FileAccess.READ)
	assert_not_null(file)
	assert_eq(file.get_as_text(), "1,two\r\n")
	file.close()

func test_csv_resource_header_mode():
	var csv = CSV.new()
	csv.headers = true
	csv.delimiter = ","

	assert_eq(csv.load_string("name,count\r\nBlazium,3\r\n"), OK)
	assert_true(csv.headers)
	assert_eq(csv.delimiter, ",")
	assert_eq(csv.rows.size(), 1)
	assert_eq(String(csv.rows[0]["name"]), "Blazium")
	assert_eq(csv.rows[0]["count"], 3)
	assert_eq(csv.convert_to_variant("#0000ff"), Color.BLUE)
	assert_eq(csv.save_to_string(), "name,count\r\nBlazium,3\r\n")

func test_csv_resource_parser_options():
	var csv = CSV.new()
	csv.headers = true
	csv.trim_fields = true
	csv.skip_empty_rows = true
	csv.comment_prefixes = PackedStringArray(["#"])
	csv.row_length_mode = CSV.ROW_LENGTH_PAD_SHORT
	csv.null_values = PackedStringArray(["", "NULL"])
	csv.true_values = PackedStringArray(["yes"])
	csv.false_values = PackedStringArray(["no"])

	assert_eq(csv.load_string("# comment\r\n name , enabled , missing \r\n Blazium , yes \r\n\r\n"), OK)
	assert_eq(csv.rows.size(), 1)
	assert_eq(String(csv.rows[0]["name"]), "Blazium")
	assert_eq(csv.rows[0]["enabled"], true)
	assert_eq(csv.rows[0]["missing"], null)
	assert_eq(csv.convert_to_variant("NULL"), null)

func test_csv_resource_indexed_mode_and_file_load():
	var csv = CSV.new()
	csv.headers = false
	assert_eq(csv.load_string("a,1\r\nb,2\r\n"), OK)
	assert_eq(csv.rows.size(), 2)
	assert_eq(csv.rows[0][0], "a")
	assert_eq(csv.rows[0][1], 1)
	assert_eq(csv.save_to_string(), "a,1\r\nb,2\r\n")

	var path = "user://dotcsv_resource.csv"
	var file = FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file)
	file.store_string("x,9\r\n")
	file.close()

	assert_eq(csv.load_file(path), OK)
	assert_eq(csv.rows.size(), 1)
	assert_eq(csv.rows[0][0], "x")
	assert_eq(csv.rows[0][1], 9)


func test_dsv_reader_streams_rows_and_options():
	var path = "user://dotcsv_stream_reader.csv"
	var file = FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file)
	file.store_string("# skip\r\n name , quote \r\n Blazium , \"Hello, CSV\"\r\n\r\n")
	file.close()

	var reader = DSVReader.new()
	var options = {
		"trim_fields": true,
		"skip_empty_rows": true,
		"comment_prefixes": PackedStringArray(["#"]),
	}
	assert_eq(reader.open(path, ",", options), OK)
	assert_eq(reader.read_row(), PackedStringArray(["name", "quote"]))
	assert_eq(reader.read_row(), PackedStringArray(["Blazium", "Hello, CSV"]))
	assert_eq(reader.read_row(), PackedStringArray())
	assert_true(reader.is_eof())
	assert_eq(reader.get_error(), OK)

func test_csv_reader_streams_typed_header_rows():
	var path = "user://dotcsv_stream_csv_reader.csv"
	var file = FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file)
	file.store_string("name,enabled,count\r\nBlazium,yes,3\r\nEngine,no,4\r\n")
	file.close()

	var reader = CSVReader.new()
	var options = {
		"true_values": PackedStringArray(["yes"]),
		"false_values": PackedStringArray(["no"]),
	}
	assert_eq(reader.open(path, ",", true, true, options), OK)

	var first = reader.read_row()
	assert_eq(String(first["name"]), "Blazium")
	assert_eq(first["enabled"], true)
	assert_eq(first["count"], 3)

	var rest = reader.read_rows(0)
	assert_eq(rest.size(), 1)
	assert_eq(String(rest[0]["name"]), "Engine")
	assert_eq(rest[0]["enabled"], false)
	assert_eq(rest[0]["count"], 4)
	assert_true(reader.is_eof())

func test_streaming_writers_roundtrip_with_readers():
	var path = "user://dotcsv_stream_writer.csv"
	var writer = CSVWriter.new()
	writer.headers = true
	writer.header_names = PackedStringArray(["name", "count", "color"])
	writer.color_as_hex = true
	assert_eq(writer.open(path), OK)
	assert_true(writer.write_row({ "name": "Blazium", "count": 3, "color": Color.html("#00ff00") }))
	assert_true(writer.write_row({ "name": "Engine", "count": 4, "color": Color.html("#0000ff") }))
	writer.close()

	var reader = CSVReader.new()
	assert_eq(reader.open(path, ",", true), OK)
	var rows = reader.read_rows(0)
	assert_eq(rows.size(), 2)
	assert_eq(String(rows[0]["name"]), "Blazium")
	assert_eq(rows[0]["count"], 3)
	assert_eq(rows[0]["color"], Color.html("#00ff00"))



func test_csv_dialect_profiles_import_and_roundtrip_dictionaries():
	var tsv = CSVDialect.from_profile("tsv")
	assert_not_null(tsv)
	assert_eq(tsv.delimiter, "\t")
	var tsv_rows = tsv.import_string("name\tcount\r\nBlazium\t3\r\n")
	assert_eq(tsv_rows.size(), 2)
	assert_eq(int(tsv_rows[1][1]), 3)

	var data = tsv.to_dictionary()
	data["headers"] = true
	var restored = CSVDialect.from_dictionary(data)
	assert_eq(restored.delimiter, "\t")
	assert_true(restored.headers)
	var header_rows = restored.import_string("name\tcount\r\nBlazium\t3\r\n")
	assert_eq(header_rows.size(), 1)
	assert_eq(header_rows[0]["name"], "Blazium")

	var excel = CSVDialect.from_profile("excel")
	var excel_rows = excel.import_string(" name , count \r\n Blazium , 3 \r\n\r\n")
	assert_eq(excel_rows.size(), 1)
	assert_eq(excel_rows[0]["name"], "Blazium")
	assert_eq(excel_rows[0]["count"], 3)

func test_csv_dialect_sniffs_delimiters_and_integrates_with_importers():
	var dialect = CSVDialect.sniff("name|count\r\nBlazium|3\r\nEngine|4\r\n")
	assert_not_null(dialect)
	assert_eq(dialect.delimiter, "|")
	assert_true(dialect.headers)

	var rows = CSVImporter.import_string_with_dialect("name|count\r\nBlazium|3\r\n", dialect)
	assert_eq(rows.size(), 1)
	assert_eq(rows[0]["name"], "Blazium")
	assert_eq(rows[0]["count"], 3)

	var path = "user://dotcsv_dialect_pipe.csv"
	var file = FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file)
	file.store_string("name|count\r\nBlazium|3\r\n")
	file.close()

	var file_rows = CSVImporter.import_with_dialect(path, dialect)
	assert_eq(file_rows.size(), 1)
	assert_eq(file_rows[0]["name"], "Blazium")

	var reader = CSVReader.new()
	assert_eq(reader.open_with_dialect(path, dialect), OK)
	var row = reader.read_row()
	assert_eq(row["count"], 3)
	reader.close()

	var table = CSVTable.from_file_with_dialect(path, dialect)
	assert_eq(table.row_count(), 1)
	assert_eq(table.get_rows()[0]["name"], "Blazium")

func test_csv_table_filters_selects_and_renames_rows():
	var table = CSVTable.from_rows([
		{ "name": "Blazium", "genre": "engine", "score": 10 },
		{ "name": "Game", "genre": "rpg", "score": 7 },
	])
	assert_eq(table.row_count(), 2)
	assert_eq(table.column_names(), PackedStringArray(["name", "genre", "score"]))

	var filtered = table.where_equals("genre", "rpg")
	assert_eq(filtered.row_count(), 1)
	assert_eq(String(filtered.get_rows()[0]["name"]), "Game")

	assert_eq(table.where_in("score", [7]).row_count(), 1)

	var selected = table.select_columns(PackedStringArray(["name", "score"]))
	assert_true(selected.get_rows()[0].has("name"))
	assert_true(selected.get_rows()[0].has("score"))
	assert_true(!selected.get_rows()[0].has("genre"))

	var renamed = table.rename_columns({ "score": "rating" })
	assert_true(renamed.get_rows()[0].has("rating"))
	assert_true(!renamed.get_rows()[0].has("score"))

func test_csv_index_lookup_and_duplicates():
	var table = CSVTable.from_rows([
		{ "id": 1, "name": "Blazium" },
		{ "id": 1, "name": "Duplicate" },
		{ "id": 2, "name": "Engine" },
	])
	var index = table.build_index("id", true)
	assert_true(index.is_unique())
	assert_true(index.has(1))
	assert_eq(index.get_all(1).size(), 2)
	assert_eq(String(index.get_row(2)["name"]), "Engine")
	assert_eq(index.duplicate_keys(), PackedStringArray(["1"]))

func test_csv_table_groups_and_joins_rows():
	var people = CSVTable.from_rows([
		{ "id": 1, "name": "Alice", "team_id": 10 },
		{ "id": 2, "name": "Bob", "team_id": 20 },
		{ "id": 3, "name": "No Team", "team_id": 30 },
	])
	var teams = CSVTable.from_rows([
		{ "team_id": 10, "team": "Red" },
		{ "team_id": 20, "team": "Blue" },
	])

	var groups = people.group_by("team_id")
	assert_eq(groups["10"].size(), 1)
	assert_eq(groups["20"].size(), 1)

	var joined = people.inner_join(teams, "team_id", "team_id")
	assert_eq(joined.row_count(), 2)
	assert_eq(String(joined.get_rows()[0]["name"]), "Alice")
	assert_eq(String(joined.get_rows()[0]["team"]), "Red")

	var left_joined = people.left_join(teams, "team_id", "team_id")
	assert_eq(left_joined.row_count(), 3)



func test_csv_chunk_processor_processes_samples_and_counts_large_files():
	var path = "user://dotcsv_chunk_source.csv"
	var file = FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file)
	file.store_string("name,count\r\nA,1\r\nB,2\r\nC,3\r\nD,4\r\nE,5\r\n")
	file.close()

	var dialect = CSVDialect.from_profile("csv")
	dialect.headers = true
	assert_eq(CSVChunkProcessor.count_rows(path, dialect), 5)

	var sample = CSVChunkProcessor.sample_file(path, 2, dialect)
	assert_eq(sample.size(), 2)
	assert_eq(sample[0]["name"], "A")
	assert_eq(sample[1]["count"], 2)

	var state = { "total": 0, "chunks": 0 }
	var err = CSVChunkProcessor.process_file(path, func(chunk, index):
		state["total"] += chunk.size()
		state["chunks"] += 1
		return index >= 0
	, 2, dialect)
	assert_eq(err, OK)
	assert_eq(state["total"], 5)
	assert_eq(state["chunks"], 3)

	var tsv = CSVDialect.from_profile("tsv")
	var tsv_path = "user://dotcsv_chunk_source.tsv"
	file = FileAccess.open(tsv_path, FileAccess.WRITE)
	assert_not_null(file)
	file.store_string("A\t1\r\nB\t2\r\n")
	file.close()
	assert_eq(CSVChunkProcessor.count_rows(tsv_path, tsv), 2)
	var tsv_sample = CSVChunkProcessor.sample_file(tsv_path, 1, tsv)
	assert_eq(tsv_sample[0][0], "A")
	assert_eq(tsv_sample[0][1], 1)

func test_csv_chunk_processor_splits_merges_and_reports_invalid_arguments():
	var path = "user://dotcsv_chunk_split_source.csv"
	var file = FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file)
	file.store_string("name,count\r\nA,1\r\nB,2\r\nC,3\r\nD,4\r\nE,5\r\n")
	file.close()

	var dialect = CSVDialect.from_profile("csv")
	dialect.headers = true
	var parts = CSVChunkProcessor.split_file(path, "user://dotcsv_chunk_split_parts", 2, dialect, true)
	assert_eq(parts.size(), 3)
	assert_eq(CSVChunkProcessor.count_rows(parts[0], dialect), 2)
	assert_eq(CSVChunkProcessor.count_rows(parts[1], dialect), 2)
	assert_eq(CSVChunkProcessor.count_rows(parts[2], dialect), 1)

	var merged_path = "user://dotcsv_chunk_merged.csv"
	assert_eq(CSVChunkProcessor.merge_files(parts, merged_path, dialect, true), OK)
	assert_eq(CSVChunkProcessor.count_rows(merged_path, dialect), 5)
	var merged = CSVImporter.import_with_dialect(merged_path, dialect)
	assert_eq(merged.size(), 5)
	assert_eq(merged[4]["name"], "E")

	assert_eq(CSVChunkProcessor.process_file(path, Callable(), 2, dialect), ERR_INVALID_PARAMETER)
	assert_eq(CSVChunkProcessor.sample_file(path, -1, dialect).size(), 0)
	assert_eq(CSVChunkProcessor.split_file(path, "user://dotcsv_chunk_split_parts", 0, dialect, true).size(), 0)
	assert_eq(CSVChunkProcessor.merge_files(PackedStringArray(), merged_path, dialect, true), ERR_INVALID_PARAMETER)
	assert_eq(CSVChunkProcessor.count_rows("user://missing_chunk.csv", dialect), -1)

func test_csv_async_task_loads_csv_rows_and_table():
	var path = "user://dotcsv_async_load.csv"
	var file = FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file)
	file.store_string("name,enabled,count\r\nBlazium,yes,3\r\nEngine,no,4\r\n")
	file.close()

	var task = CSVAsyncTask.load_csv(path, ",", true, true, {
		"true_values": PackedStringArray(["yes"]),
		"false_values": PackedStringArray(["no"]),
	})
	assert_eq(task.start(), OK)
	task.wait_to_finish()
	assert_true(task.is_done())
	assert_true(!task.is_running())
	assert_true(!task.is_cancelled())
	assert_eq(task.get_error(), "")
	assert_eq(task.get_progress(), 1.0)
	assert_eq(task.get_rows().size(), 2)
	assert_eq(String(task.get_rows()[0]["name"]), "Blazium")
	assert_eq(task.get_rows()[0]["enabled"], true)
	assert_eq(task.get_rows()[0]["count"], 3)
	assert_eq(task.get_table().row_count(), 2)

func test_csv_async_task_loads_dsv_rows():
	var path = "user://dotcsv_async_load_dsv.csv"
	var file = FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file)
	file.store_string("# skip\r\n a | b \r\n c | d \r\n")
	file.close()

	var task = CSVAsyncTask.load_dsv(path, "|", {
		"trim_fields": true,
		"comment_prefixes": PackedStringArray(["#"]),
	})
	assert_eq(task.start(), OK)
	task.wait_to_finish()
	assert_true(task.is_done())
	assert_eq(task.get_error(), "")
	assert_eq(task.get_rows().size(), 2)
	assert_eq(task.get_rows()[0], PackedStringArray(["a", "b"]))
	assert_eq(task.get_rows()[1], PackedStringArray(["c", "d"]))

func test_csv_async_task_saves_csv_rows():
	var path = "user://dotcsv_async_save.csv"
	var rows = [
		{ "name": "Blazium", "count": 3 },
		{ "name": "Engine", "count": 4 },
	]
	var task = CSVAsyncTask.save_csv(path, rows, ",", true, {
		"header_names": PackedStringArray(["name", "count"]),
	})
	assert_eq(task.start(), OK)
	task.wait_to_finish()
	assert_true(task.is_done())
	assert_eq(task.get_error(), "")
	assert_eq(task.get_progress(), 1.0)

	var loaded = CSVImporter.import_with_headers(path)
	assert_eq(loaded.size(), 2)
	assert_eq(String(loaded[0]["name"]), "Blazium")
	assert_eq(loaded[0]["count"], 3)

func test_csv_async_task_cancels_and_reports_errors():
	var cancelled = CSVAsyncTask.load_dsv("user://does_not_need_to_exist.csv")
	cancelled.cancel()
	assert_eq(cancelled.start(), OK)
	cancelled.wait_to_finish()
	assert_true(cancelled.is_done())
	assert_true(cancelled.is_cancelled())
	assert_eq(cancelled.get_error(), "")

	var failed = CSVAsyncTask.load_csv("user://missing_async.csv", "::")
	assert_eq(failed.start(), OK)
	failed.wait_to_finish()
	assert_true(failed.is_done())
	assert_true(!failed.is_cancelled())
	assert_true(!failed.get_error().is_empty())



func test_csv_table_filters_maps_and_mutates_rows():
	var table = CSVTable.from_rows([
		{ "name": "A", "genre": "rpg", "score": 9 },
		{ "name": "B", "genre": "puzzle", "score": 7 },
		{ "name": "C", "genre": "rpg", "score": 8 },
	])

	var filtered = table.filter_rows(func(row, index): return index >= 0 and row["genre"] == "rpg")
	assert_eq(filtered.row_count(), 2)
	assert_eq(filtered.get_rows()[1]["name"], "C")

	var mapped = table.map_rows(func(row, index): return {
		"name": row["name"],
		"slot": index,
		"label": "%s:%s" % [row["name"], row["score"]],
	})
	assert_eq(mapped.get_rows()[0]["label"], "A:9")
	assert_eq(mapped.get_rows()[2]["slot"], 2)

	var with_constant = table.with_column("source", "manual")
	assert_eq(with_constant.get_rows()[0]["source"], "manual")
	var with_callable = table.with_column("tier", func(row, index): return "high" if row["score"] >= 9 or index == 0 else "normal")
	assert_eq(with_callable.get_rows()[0]["tier"], "high")
	assert_eq(with_callable.get_rows()[1]["tier"], "normal")

	var dropped = with_callable.drop_columns(PackedStringArray(["genre", "tier"]))
	assert_true(!dropped.get_rows()[0].has("genre"))
	assert_true(!dropped.get_rows()[0].has("tier"))
	assert_true(dropped.get_rows()[0].has("name"))

func test_csv_table_sorts_limits_and_deduplicates_rows():
	var table = CSVTable.from_rows([
		{ "name": "A", "team": "blue", "score": 9 },
		{ "name": "B", "team": "red", "score": 7 },
		{ "name": "C", "team": "blue", "score": 8 },
		{ "name": "C", "team": "blue", "score": 8 },
	])

	var sorted_score = table.sort_by("score")
	assert_eq(sorted_score.get_rows()[0]["name"], "B")
	assert_eq(sorted_score.get_rows()[3]["name"], "A")

	var sorted_desc = table.sort_by("score", false)
	assert_eq(sorted_desc.get_rows()[0]["name"], "A")

	var sorted_columns = table.sort_by_columns(PackedStringArray(["team", "score"]))
	assert_eq(sorted_columns.get_rows()[0]["name"], "C")
	assert_eq(sorted_columns.get_rows()[2]["name"], "A")
	assert_eq(sorted_columns.get_rows()[3]["name"], "B")

	var page = sorted_score.limit(2, 1)
	assert_eq(page.row_count(), 2)
	assert_eq(page.get_rows()[0]["name"], "C")

	var unique_teams = table.distinct(PackedStringArray(["team"]))
	assert_eq(unique_teams.row_count(), 2)
	assert_eq(unique_teams.get_rows()[0]["name"], "A")
	var unique_rows = table.distinct()
	assert_eq(unique_rows.row_count(), 3)


func test_csv_row_model_saves_and_loads_schema_files():
	var schema = {
		"id": { "type": "int", "required": true },
		"tint": { "type": "color" },
	}
	var model = CSVRowModel.from_schema(schema)
	var path = "user://dotcsv_row_model_schema.treschema"
	assert_eq(model.save_schema(path), OK)

	var loaded = CSVRowModel.from_file(path)
	assert_not_null(loaded)
	assert_eq(loaded.get_schema(), schema)

	var assigned = CSVRowModel.new()
	assert_eq(assigned.load_schema(path), OK)
	var casted = assigned.cast_row({ "id": "12", "tint": "#ff00ff" })
	assert_eq(casted["id"], 12)
	assert_eq(typeof(casted["tint"]), TYPE_COLOR)

func test_csv_row_model_infers_schemas_from_rows_and_tables():
	var rows = [
		{ "id": "1", "score": "2", "enabled": "true", "tint": "#ff00ff", "name": "Alpha" },
		{ "id": "2", "score": 3.5, "enabled": false, "tint": "#00ff00", "name": "Beta", "optional": null },
	]
	var model = CSVRowModel.infer_from_rows(rows)
	var schema = model.get_schema()
	assert_eq(schema["id"]["type"], "int")
	assert_eq(schema["score"]["type"], "float")
	assert_eq(schema["enabled"]["type"], "bool")
	assert_eq(schema["tint"]["type"], "color")
	assert_eq(schema["name"]["type"], "string")
	assert_eq(schema["optional"]["type"], "variant")
	assert_eq(schema["id"]["required"], true)
	assert_eq(schema["optional"]["required"], false)

	var table = CSVTable.from_rows(rows)
	var table_model = CSVRowModel.infer_from_table(table, { "required_by_default": true })
	assert_eq(table_model.get_schema()["optional"]["required"], true)

func test_csv_row_model_casts_defaults_and_validates_rows():
	var model = CSVRowModel.from_schema({
		"id": { "type": "int", "required": true },
		"name": { "type": "string", "default": "" },
		"status": { "type": "string", "enum": ["new", "active", "done"] },
		"enabled": { "type": "bool", "default": true },
	})
	assert_eq(model.get_field_names(), PackedStringArray(["id", "name", "status", "enabled"]))

	var casted = model.cast_row({ "id": "7", "status": "active" })
	assert_eq(casted["id"], 7)
	assert_eq(casted["name"], "")
	assert_eq(casted["status"], "active")
	assert_eq(casted["enabled"], true)

	var ok_report = model.validate_row({ "id": "7", "status": "active" })
	assert_true(ok_report["ok"])
	assert_eq(ok_report["errors"].size(), 0)

	var bad_report = model.validate_row({ "status": "archived" })
	assert_true(!bad_report["ok"])
	assert_eq(bad_report["errors"].size(), 2)

func test_csv_row_model_casts_array_rows_and_serializes():
	var model = CSVRowModel.from_schema({
		"id": { "type": "int" },
		"name": { "type": "string", "default": "Unknown" },
		"enabled": { "type": "bool", "default": false },
	})
	var casted = model.cast_row(["12", "Blazium", "yes"])
	assert_eq(casted["id"], 12)
	assert_eq(casted["name"], "Blazium")
	assert_eq(casted["enabled"], true)

	var serialized = model.serialize_row({ "id": 13 }, true)
	assert_eq(serialized["name"], "Unknown")
	assert_eq(serialized["enabled"], false)
	var sparse = model.serialize_row({ "id": 13 }, false)
	assert_true(!sparse.has("name"))
	assert_true(!sparse.has("enabled"))

func test_csv_table_applies_and_validates_row_models():
	var model = CSVRowModel.from_schema({
		"id": { "type": "int", "required": true },
		"enabled": { "type": "bool", "default": true },
	})
	var table = CSVTable.from_rows([
		{ "id": "1", "enabled": "false" },
		{ "enabled": "true" },
	])
	var typed = table.apply_model(model)
	assert_eq(typed.row_count(), 2)
	assert_eq(typed.get_rows()[0]["id"], 1)
	assert_eq(typed.get_rows()[0]["enabled"], false)

	var reports = table.validate_model(model)
	assert_eq(reports.size(), 2)
	assert_true(reports[0]["ok"])
	assert_true(!reports[1]["ok"])
	assert_eq(reports[1]["index"], 1)

func test_resource_importer_csv_is_available_in_editor_builds():
	# Editor-only ResourceImporter classes are registered but not script-instantiable.
	assert_true(ClassDB.class_exists("ResourceImporterCSV"))
