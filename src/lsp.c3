module thrust;
import std::io, std::collections, std::encoding::json, std::os, libc;

<*
 `thrust --lsp`: a language server on stdin and stdout. The editor sends the text of the open
 files, and the server compiles a file at every change, without building it, to publish its
 diagnostics.
*>

// The text of the files open in the editor, by canonical path: the compiler reads them instead of the disk.
HashMap{String, String} open_documents;
// The uri that the editor gave to each open file, by canonical path, to answer with the same one.
HashMap{String, String} document_uris;
// The files that have diagnostics in the editor, to clear them when they have no more.
List{String} published_uris;

// Where a compilation returns when it stops, instead of leaving the server.
JmpBuf* bailout;

const int LSP_ERROR = 1;
const int LSP_WARNING = 2;

fn String? open_document(String path) => open_documents.get(canonical_path(path));

<*
 Serves the editor until it sends `exit`: 0 after a `shutdown`, 1 otherwise or when `input` ends.
*>
fn int serve(Options* options, InStream input, OutStream output)
{
	open_documents.init(mem);
	document_uris.init(mem);
	published_uris.init(mem);
	defer
	{
		open_documents.free();
		document_uris.free();
		published_uris.free();
	}
	bool shutdown;
	while (true)
	{
		@pool()
		{
			String? body = read_message(input);
			if (catch body) return 1;
			Object*? message = json::tparse(body);
			if (catch message) continue;
			String method = message.get_string("method") ?? "";
			Object* id = message.get("id") ?? null;
			Object* params = message.get("params") ?? object::new_obj(tmem);
			switch (method)
			{
				case "initialize":
					respond(output, id, `{"capabilities":{"textDocumentSync":1,"definitionProvider":true},"serverInfo":{"name":"thrust"}}`);
				case "shutdown":
					shutdown = true;
					respond(output, id, "null");
				case "exit":
					return shutdown ? 0 : 1;
				case "textDocument/didOpen":
					Object* document = params.get("textDocument") ?? object::new_obj(tmem);
					String uri = document.get_string("uri") ?? "";
					update_document(uri, document.get_string("text") ?? "");
					check_document(options, output, uri);
				case "textDocument/didChange":
					String uri = (params.get("textDocument") ?? object::new_obj(tmem)).get_string("uri") ?? "";
					Object* changes = params.get("contentChanges") ?? object::new_array(tmem);
					if (!changes.get_len()) continue;
					// The server asks for the whole text at every change: the last one is the text now.
					update_document(uri, changes.get_at(changes.get_len() - 1).get_string("text") ?? "");
					check_document(options, output, uri);
				case "textDocument/definition":
					respond(output, id, definition(options, params));
				case "textDocument/didClose":
					close_document((params.get("textDocument") ?? object::new_obj(tmem)).get_string("uri") ?? "");
				default:
					// Requests need an answer, notifications that the server does not know are ignored.
					if (id && !method.starts_with("$/")) respond_error(output, id, -32601, string::tformat("unknown method `%s`", method));
			}
		};
	}
}

<*
 The body of the next message: headers, an empty line, then `Content-Length` bytes.
*>
fn String? read_message(InStream input)
{
	sz length = -1;
	while (true)
	{
		String line = io::treadline(input)!;
		if (!line.len) break;
		if (line.starts_with("Content-Length:")) length = line[15..].trim().to_long() ?? -1;
	}
	if (length < 0) return read_message(input);
	char[] body = mem::talloc_array(char, length);
	io::read_all(input, body)!;
	return (String)body;
}

fn void send(OutStream output, String body)
{
	(void)io::fprintf(output, "Content-Length: %d\r\n\r\n%s", body.len, body);
	(void)output.flush();
}

fn void respond(OutStream output, Object* id, String result)
{
	send(output, string::tformat(`{"jsonrpc":"2.0","id":%s,"result":%s}`, id_json(id), result));
}

fn void respond_error(OutStream output, Object* id, int code, String message)
{
	send(output, string::tformat(`{"jsonrpc":"2.0","id":%s,"error":{"code":%d,"message":%s}}`, id_json(id), code, json_string(message)));
}

fn String id_json(Object* id)
{
	if (!id) return "null";
	if (id.is_string()) return json_string(id.s);
	if (id.is_int()) return string::tformat("%d", (long)id.i);
	return "null";
}

fn String json_string(String text)
{
	DString out;
	out.init(tmem);
	out.append_char('"');
	foreach (c : text)
	{
		switch (c)
		{
			case '"':  out.append(`\"`);
			case '\\': out.append(`\\`);
			case '\n': out.append(`\n`);
			case '\r': out.append(`\r`);
			case '\t': out.append(`\t`);
			default:
				if (c < 0x20)
				{
					out.appendf(`\u%04x`, c);
				}
				else
				{
					out.append_char(c);
				}
		}
	}
	out.append_char('"');
	return out.str_view();
}

<*
 The path of a `file://` uri, with its `%XX` escapes decoded.
*>
fn String uri_to_path(String uri)
{
	String rest = uri.starts_with("file://") ? uri[7..] : uri;
	DString path;
	path.init(tmem);
	for (sz i = 0; i < rest.len; i++)
	{
		if (rest[i] == '%' && i + 2 < rest.len)
		{
			if (try value = rest[i + 1:2].to_int(16))
			{
				path.append_char((char)value);
				i += 2;
				continue;
			}
		}
		path.append_char(rest[i]);
	}
	return path.str_view();
}

fn String path_to_uri(String path)
{
	String canonical = canonical_path(path);
	if (try uri = document_uris.get(canonical)) return uri;
	return file_uri(canonical);
}

<*
 The `file://` uri of an absolute path, escaped as editors do.
*>
fn String file_uri(String path)
{
	DString out;
	out.init(tmem);
	out.append("file://");
	foreach (c : path)
	{
		if (c.is_alnum() || "/-._~".contains_char(c))
		{
			out.append_char(c);
		}
		else
		{
			out.appendf("%%%02X", c);
		}
	}
	return out.str_view();
}

fn void update_document(String uri, String text)
{
	String path = canonical_path(uri_to_path(uri));
	if (try old = open_documents.get(path)) free(old);
	if (try old = document_uris.get(path)) free(old);
	open_documents.set(path, text.treplace("\r\n", "\n").copy(mem));
	document_uris.set(path, uri.copy(mem));
}

fn void close_document(String uri)
{
	String path = canonical_path(uri_to_path(uri));
	if (try old = open_documents.get(path)) free(old);
	if (try old = document_uris.get(path)) free(old);
	open_documents.remove(path);
	document_uris.remove(path);
}

<*
 Compiles the file without building it. The compilation stops early on some errors: they are in `diagnostics`.
*>
fn void compile_for_editor(Options* options, String path)
{
	String target_name = options.target.len ? options.target : host_target_name();
	Target* target = find_target(target_name);
	JmpBuf point;
	bailout = &point;
	defer bailout = null;
	if (libc::setjmp(&point))
	{
		recovery = null;
		return;
	}
	Program program = parse_file(path, options, target);
	// A file open alone may be a part of a program: only check the entry function that it has.
	if (program.find(program.entry)) check_entry(&program, program.entry);
	(void)generate(&program, options, target);
}

fn void check_document(Options* options, OutStream output, String uri)
{
	Options compiling = *options;
	compiling.silent = true;
	compile_for_editor(&compiling, uri_to_path(uri));
	publish(output, uri);
}

<*
 The place in the file of `params` where the editor points: the canonical path, the line from 1 and the
 byte column from 1, after a compilation that recorded the references.
*>
struct Cursor
{
	String path;
	int    line;
	int    col;
}

fn Cursor locate_cursor(Options* options, Object* params)
{
	String uri = (params.get("textDocument") ?? object::new_obj(tmem)).get_string("uri") ?? "";
	Object* position = params.get("position") ?? object::new_obj(tmem);
	String path = uri_to_path(uri);
	Options compiling = *options;
	compiling.silent = true;
	recording = true;
	compile_for_editor(&compiling, path);
	recording = false;
	int line = (position.get_int("line") ?? 0) + 1;
	String[] lines = (sources.get(path) ?? read_source(path)).tsplit("\n");
	String text = line <= lines.len ? lines[line - 1] : "";
	return { canonical_path(path), line, (int)byte_column(text, position.get_long("character") ?? 0) + 1 };
}

<*
 The byte of `line` at `character` UTF-16 code units from its start.
*>
fn sz byte_column(String line, long character)
{
	long units;
	foreach (i, c : line)
	{
		if ((c & 0xC0) == 0x80) continue;
		if (units >= character) return i;
		units += (c & 0xF8) == 0xF0 ? 2 : 1;
	}
	return line.len;
}

<*
 The narrowest reference under the cursor, also when the cursor is right after the word.
*>
fn Reference*? reference_at(Cursor cursor)
{
	Reference* best;
	foreach (&reference : references)
	{
		Loc use = reference.use;
		if (use.line != cursor.line || cursor.col < use.col || cursor.col > use.col + use.len) continue;
		if (canonical_path(use.file) != cursor.path) continue;
		if (!best || use.len < best.use.len) best = reference;
	}
	if (!best) return NOT_FOUND~;
	return best;
}

fn String location_json(Loc loc) => string::tformat(`{"uri":%s,"range":%s}`, json_string(path_to_uri(loc.file)), range_json(loc));

fn String definition(Options* options, Object* params)
{
	Reference*? found = reference_at(locate_cursor(options, params));
	if (catch found) return "null";
	return location_json(found.definition.loc);
}

struct EditorDiagnostic
{
	String  uri;
	Loc     loc;
	int     severity;
	String  code;
	DString message;
	DString related;
}

<*
 Sends the diagnostics of the last compilation, by file, and clears the files that had some before.
 A note with a position becomes related information, a help or a note without one goes in the message.
*>
fn void publish(OutStream output, String uri)
{
	List{EditorDiagnostic} found;
	found.tinit();
	foreach (diagnostic : diagnostics)
	{
		if (!diagnostic.severity.attached())
		{
			EditorDiagnostic entry = {
				.uri = diagnostic.loc.file.len ? path_to_uri(diagnostic.loc.file) : uri, .loc = diagnostic.loc,
				.severity = diagnostic.severity == ERROR ? LSP_ERROR : LSP_WARNING, .code = diagnostic.code,
			};
			entry.message.init(tmem);
			entry.related.init(tmem);
			entry.message.append(diagnostic.message);
			found.push(entry);
			continue;
		}
		if (!found.len()) continue;
		EditorDiagnostic* owner = &found[found.len() - 1];
		if (diagnostic.severity == NOTE && diagnostic.loc.file.len)
		{
			if (owner.related.len()) owner.related.append_char(',');
			owner.related.appendf(`{"location":%s,"message":%s}`, location_json(diagnostic.loc), json_string(diagnostic.message));
			continue;
		}
		owner.message.appendf("\n%s: %s", diagnostic.severity == NOTE ? "note" : "help", diagnostic.message);
	}
	List{String} uris;
	uris.tinit();
	uris.push(uri);
	foreach (entry : found) if (!uris.contains(entry.uri)) uris.push(entry.uri);
	foreach (old : published_uris) if (!uris.contains(old)) uris.push(old);
	foreach (target : uris)
	{
		DString list;
		list.init(tmem);
		foreach (&entry : found)
		{
			if (entry.uri != target) continue;
			if (list.len()) list.append_char(',');
			list.appendf(`{"range":%s,"severity":%d,"source":"thrust","message":%s`, range_json(entry.loc), entry.severity, json_string(entry.message.str_view()));
			if (entry.code.len) list.appendf(`,"code":%s`, json_string(entry.code));
			if (entry.related.len()) list.appendf(`,"relatedInformation":[%s]`, entry.related.str_view());
			list.append_char('}');
		}
		send(output, string::tformat(`{"jsonrpc":"2.0","method":"textDocument/publishDiagnostics","params":{"uri":%s,"diagnostics":[%s]}}`, json_string(target), list.str_view()));
	}
	foreach (old : published_uris) free(old);
	published_uris.clear();
	foreach (entry : found) if (!published_uris.contains(entry.uri)) published_uris.push(entry.uri.copy(mem));
}

<*
 A position for the editor: lines from 0, and columns in UTF-16 code units of the line.
*>
fn String range_json(Loc loc)
{
	if (loc.line < 1) return `{"start":{"line":0,"character":0},"end":{"line":0,"character":0}}`;
	String text = sources.get(loc.file) ?? "";
	String[] lines = text.tsplit("\n");
	String line = loc.line <= lines.len ? lines[loc.line - 1] : "";
	sz col = min((sz)loc.col - 1, line.len);
	sz stop = min(col + (sz)loc.len, line.len);
	sz start = utf16_length(line[:col]);
	sz end = start + utf16_length(line[col:stop - col]);
	return string::tformat(`{"start":{"line":%d,"character":%d},"end":{"line":%d,"character":%d}}`, loc.line - 1, start, loc.line - 1, end);
}

fn sz utf16_length(String text)
{
	sz units;
	foreach (c : text)
	{
		if ((c & 0xC0) == 0x80) continue;
		units += (c & 0xF8) == 0xF0 ? 2 : 1;
	}
	return units;
}
