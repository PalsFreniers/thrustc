module thrust;
import std::io, std::collections, std::encoding::json, std::os, libc, std::math;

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

// The standard library, after the directories of the project of a file: the options of the server do not have it.
String[] editor_library;
// What reading the project of the last file gave: its errors, or the dependencies that are not cloned.
Diagnostic[] project_diagnostics;  // In the memory of the message, after the compilation of the file.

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
					respond(output, id, `{"capabilities":{"textDocumentSync":1,"definitionProvider":true,"hoverProvider":true,"completionProvider":{"triggerCharacters":[".",":"]}},"serverInfo":{"name":"thrust"}}`);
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
				case "textDocument/hover":
					respond(output, id, hover(options, params));
				case "textDocument/completion":
					respond(output, id, completion(options, params));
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
 Compiles the file without building it. The compilation stops early on some errors: they are in `compilation`.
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
		compilation.recovery = null;
		return;
	}
	Program program = parse_file(path, options, target);
	// A file open alone may be a part of a program: only check the entry function that it has.
	if (program.find(program.entry)) check_entry(&program, program.entry);
	(void)generate(&program, options, target);
}

fn void check_document(Options* options, OutStream output, String uri)
{
	String path = uri_to_path(uri);
	Options compiling = editor_options(options, path);
	if (is_project_file(path))
	{
		begin_compilation(0);
	}
	else
	{
		compile_for_editor(&compiling, path);
	}
	foreach (diagnostic : project_diagnostics)
	{
		// The compilation forgot the text of `project.phrt`, which places them.
		if (diagnostic.loc.file.len && !compilation.sources.has_key(diagnostic.loc.file)) compilation.add_source(diagnostic.loc.file, read_source(diagnostic.loc.file));
		compilation.add(diagnostic);
	}
	publish(output, uri);
}

fn bool is_project_file(String path) => (path.file_tbasename() ?? "") == PROJECT_FILE;

<*
 The options of the file `path`: in a project, those of the target whose root file is in the closest
 directory above it, of `thrust test` for a file of `tests/`, or the directories of every target for the
 others; otherwise those of the server. When the project has an error, the file is checked as if it had
 none; the diagnostics of the project are in `project_diagnostics`.
*>
fn Options editor_options(Options* global, String path)
{
	// Not those of the last message.
	begin_compilation(0);
	project_diagnostics = {};
	Options plain = *global;
	plain.silent = true;
	plain.include_paths = {};
	plain.include_paths.tinit();
	plain.include_paths.push_all(global.include_paths.array_view());
	plain.include_paths.push_all(editor_library);
	plain.library_paths = editor_library;
	String? file = find_project(canonical_path(path).path_tdirname() ?? ".");
	if (catch file) return plain;
	JmpBuf point;
	bailout = &point;
	defer bailout = null;
	if (libc::setjmp(&point))
	{
		compilation.recovery = null;
		project_diagnostics = compilation.copy_diagnostics();
		return plain;
	}
	Project project = read_project(file, global);
	String canonical = canonical_path(path);
	String tests = string::tformat("%s/", canonical_path(project.path("tests")));
	Options options;
	if (canonical.starts_with(tests))
	{
		Build build = project.every_target();
		options = project.test_options(&build, global, editor_library, false, canonical[tests.len..], offline: true);
	}
	else
	{
		Build* best;
		sz depth;
		foreach (&build : project.builds)
		{
			String directory = string::tformat("%s/", canonical_path(project.main(build).path_tdirname()!!));
			if (canonical.starts_with(directory) && directory.len > depth)
			{
				best = build;
				depth = directory.len;
			}
		}
		Build every = project.every_target();
		every.main = canonical;
		options = project.options(best ?: &every, global, editor_library, false, offline: true);
	}
	options.silent = true;
	project_diagnostics = compilation.copy_diagnostics();
	return options;
}

<*
 The place in the file of `params` where the editor points: the canonical path, the line from 1 and the
 byte column from 1, after a compilation that recorded the references.
*>
struct Cursor
{
	String file;  // As the compilation names it.
	String path;
	int    line;
	int    col;
}

fn Cursor cursor_of(Object* params)
{
	String uri = (params.get("textDocument") ?? object::new_obj(tmem)).get_string("uri") ?? "";
	Object* position = params.get("position") ?? object::new_obj(tmem);
	String path = uri_to_path(uri);
	int line = (position.get_int("line") ?? 0) + 1;
	// Not read_source, which stops the server when the file is missing.
	String source = open_document(path) ?? (String)(file::load_temp(path) ?? "");
	String[] lines = source.tsplit("\n");
	String text = line <= lines.len ? lines[line - 1] : "";
	return { path, canonical_path(path), line, (int)byte_column(text, position.get_long("character") ?? 0) + 1 };
}

fn void compile_quietly(Options* options, String path)
{
	Options compiling = editor_options(options, path);
	compile_for_editor(&compiling, path);
}

fn Cursor locate_cursor(Options* options, Object* params)
{
	Cursor cursor = cursor_of(params);
	recording = true;
	compile_quietly(options, cursor.file);
	recording = false;
	return cursor;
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
	if (is_project_file(cursor_of(params).file)) return "null";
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
	foreach (diagnostic : compilation.diagnostics)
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
	String text = compilation.sources.get(loc.file) ?? "";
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

<*
 The hover text of a symbol: its declaration as the compiler sees it, in a code block, then what is
 computed about it.
*>
fn String Parser.about(&self, Symbol* symbol)
{
	// An instance is named with its types, `Pair[int,int]`; an `alloc` has only its token.
	String name = symbol.name.len || !symbol.token ? symbol.name : symbol.token.text;
	switch (symbol.kind)
	{
		case GENERIC:
			return code_block(symbol.text, "generic function, compiled for each list of types");
		case GENERIC_TYPE:
			return code_block(symbol.text, "generic type, made for each list of types");
		case NAMESPACE:
			return code_block(symbol.text, "namespace");
		case PACK:
			DString types;
			types.tinit();
			foreach (i, type : symbol.arguments) types.appendf(i ? ", `%s`" : ": `%s`", type.name);
			return code_block(string::tformat("%s...", name), string::tformat("pack of %d type%s%s", symbol.arguments.len, symbol.arguments.len == 1 ? "" : "s", types.str_view()));
		case FUNCTION:
			return code_block(symbol.text.len ? symbol.text : string::tformat("fn %s", name), string::tformat("stack: `%s`", stack_effect(&symbol.function.signature)));
		case MACRO:
			DString body;
			body.tinit();
			foreach (i, token : symbol.body)
			{
				if (i == 12) { body.append(" …"); break; }
				body.appendf(token.kind == STR ? ` "%s"` : " %s", token.text);
			}
			return code_block(string::tformat("define %s%s end", name, body.str_view()));
		case CONST:
			return code_block(string::tformat("const %s %s end", name, shown_value(symbol.type, symbol.value, symbol.text)), string::tformat("type: `%s`", symbol.type.label()));
		case MEMORY:
			if (!symbol.declared) return code_block(string::tformat("alloc %s", name), string::tformat("%d bytes", symbol.size));
			return code_block(string::tformat("alloc %s", name), string::tformat("type: `%s`", symbol.declared.type.label()));
		case BINDING:
			if (!symbol.declared) return code_block(name, "untyped binding");
			return code_block(string::tformat("%s %s", symbol.declared.type.label(), name), "binding");
		case TYPE:
			TypeInfo* info = symbol.type.info();
			String size = string::tformat("size %d, alignment %d", symbol.size, symbol.align);
			if (!symbol.token) return code_block(name, string::tformat("built-in type, %s", size));
			if (info.enumeration) return code_block(string::tformat("enum %s %s", symbol.type.base().label(), name), size);
			if (symbol.model) return code_block(string::tformat("model %s", name), string::tformat("%d method%s", symbol.model.methods.len(), symbol.model.methods.len() == 1 ? "" : "s"));
			switch (info.kind)
			{
				case STRUCTURE: return code_block(string::tformat("struct %s", name), size);
				case UNION:     return code_block(string::tformat("union %s", name), size);
				case NOMINAL:   return code_block(string::tformat("type %s %s", name, info.pointee.label()), size);
				default:        return code_block(string::tformat("type %s %s", name, symbol.type.label()), size);
			}
	}
}

fn String about_field(Symbol* owner, Field* field)
{
	if (owner.type.info().enumeration) return code_block(string::tformat("%s::%s", owner.name, field.name), string::tformat("value: `%s`", shown_value(owner.type, field.offset, "")));
	return code_block(string::tformat("%s %s", field.type.label(), field.name), string::tformat("member of `%s`, type: `%s`", owner.name, field.type.label()));
}

fn String code_block(String code, String details = "")
{
	if (!details.len) return string::tformat("```thrust\n%s\n```", code);
	return string::tformat("```thrust\n%s\n```\n%s", code, details);
}

fn String stack_effect(Signature* signature)
{
	String ins = describe_types(&signature.ins);
	String outs = describe_types(&signature.outs);
	if (!ins.len) return outs.len ? string::tformat("-> %s", outs) : "->";
	return outs.len ? string::tformat("%s -> %s", ins, outs) : string::tformat("%s ->", ins);
}

<*
 A value as it is written in a program; a constant string keeps its text in `text`.
*>
fn String shown_value(DataType type, long value, String text)
{
	DataType base = type.base();
	if (base == STRING) return string::tformat("\"%s\"", text);
	if (base == BOOL) return value ? "true" : "false";
	if (base.is_float())
	{
		double real = as_double(value);
		if (real != real) return "nan";
		if (math::is_inf(real)) return real > 0 ? "+inf" : "-inf";
		String shown = string::tformat("%g", real);
		// `2` would be an `int` literal.
		return shown.contains(".") || shown.contains("e") ? shown : string::tformat("%s.0", shown);
	}
	if (base.is_address()) return value ? string::tformat("0x%x", value) : "null";
	if (base.is_int() && !base.is_signed()) return string::tformat("%d", (ulong)value);
	return string::tformat("%d", value);
}

<*
 The comment right above the line of `loc`, without blank line between them, and above the `#pragma`
 lines of the declaration: lines of `//`, or a block `/* */` whose `/**` and leading `*` are removed.
*>
fn String doc_comment(Loc loc)
{
	String? source = compilation.sources.get(loc.file);
	if (catch source) return "";
	String[] lines = source.tsplit("\n");
	sz last = (sz)loc.line - 2;
	while (last >= 0 && lines[last].trim().starts_with("#pragma")) last--;
	if (last < 0) return "";
	List{String} found;
	found.tinit();
	if (lines[last].trim().ends_with("*/"))
	{
		sz first = last;
		while (!lines[first].trim().starts_with("/*"))
		{
			// Another comment closes above: the last line ends a comment that follows code.
			if (!first || lines[first - 1].contains("*/")) return "";
			first--;
		}
		for (sz i = first; i <= last; i++)
		{
			String line = lines[i].trim();
			if (i == last) line = line[:line.len - 2].trim();
			if (i == first)
			{
				line = line.trim_left("/").trim_left("*");
			}
			else if (line.starts_with("*"))
			{
				line = line[1..];
			}
			found.push(line.trim());
		}
	}
	else
	{
		sz first = last + 1;
		while (first > 0 && lines[first - 1].trim().starts_with("//")) first--;
		for (sz i = first; i <= last; i++) found.push(lines[i].trim().trim_left("/").trim());
	}
	while (found.len() && !found[0].len) found.remove_at(0);
	while (found.len() && !found[found.len() - 1].len) found.pop()!!;
	// Hard line breaks: the lines of a comment, such as `@param` ones, stay apart in Markdown.
	return string::join(tmem, found.array_view(), "  \n");
}

fn String hover(Options* options, Object* params)
{
	if (is_project_file(cursor_of(params).file)) return "null";
	Reference*? found = reference_at(locate_cursor(options, params));
	if (catch found) return "null";
	String text = found.info;
	if (found.documented)
	{
		String doc = doc_comment(found.definition.loc);
		if (doc.len) text = string::tformat("%s\n\n---\n\n%s", text, doc);
	}
	return string::tformat(`{"contents":{"kind":"markdown","value":%s},"range":%s}`, json_string(text), range_json(found.use));
}

// Set by the server during the compilation that looks for the completions at this place.
Cursor* completion_point;
// The path of an `addin` under the cursor, which `Parser.include` completes.
Token* include_completion;
List{String} completions;
bool completed;

fn String completion(Options* options, Object* params)
{
	Cursor cursor = cursor_of(params);
	if (is_project_file(cursor.file)) return project_completion(cursor);
	completion_point = &cursor;
	include_completion = null;
	completions.tinit();
	completed = false;
	method_token = null;
	receiver = {};
	candidates.tinit();
	compile_quietly(options, cursor.file);
	completion_point = null;
	if (method_token) offer_methods();
	// Its address may be that of a word of the next compilation.
	method_token = null;
	return string::tformat("[%s]", string::join(tmem, completions.array_view(), ","));
}

<*
 Called for each word that the parser reads from a file. The word under the cursor, or else the first one
 after it, is where the completions are taken: the names visible there are those of the parser then.
*>
fn void Parser.notice(&self, Token* token)
{
	Cursor* at = completion_point;
	if (completed || token.loc.file != at.file) return;
	Loc loc = token.loc;
	bool under = loc.line == at.line && loc.col <= at.col && at.col <= loc.col + loc.len;
	if (!under && (loc.line < at.line || (loc.line == at.line && loc.col < at.col))) return;
	completed = true;
	if (token.kind == STR)
	{
		if (under) include_completion = token;
		return;
	}
	String typed = under ? token.text[:at.col - loc.col] : "";
	if (typed.len && typed[0] == ':' && (typed.len == 1 || typed[1] != ':')) method_token = token;
	self.complete(typed, { at.file, at.line, under ? loc.col : at.col, 0 });
}

<*
 At the end of the file, when the cursor is after the last word.
*>
fn void Parser.notice_end(&self)
{
	if (completed) return;
	completed = true;
	Cursor* at = completion_point;
	self.complete("", { at.file, at.line, at.col, 0 });
}

<*
 The completions of the start `typed` of a word at `place`: the enumerators after `Enum::`, the members
 after `name.path.`, otherwise all the names, keywords and intrinsics.
*>
fn void Parser.complete(&self, String typed, Loc place)
{
	sz lead;
	while (lead < typed.len && !typed[lead].is_alnum() && typed[lead] != '_') lead++;
	if (try colons = typed.rindex_of("::"))
	{
		Symbol*? owner = self.lookup(typed[lead:colons - lead]);
		if (catch owner) return;
		if (owner.kind != TYPE || !owner.type.info().enumeration) return;
		place = edited(place, colons + 2, typed.len);
		foreach (&field : owner.fields) offer(field.name, 20, about_field(owner, field), field.token, place);
		return;
	}
	if (try dot = typed.rindex_of("."))
	{
		if (dot < lead) return;
		Symbol*? owner = self.path_type(typed[lead:dot - lead]);
		if (catch owner) return;
		place = edited(place, dot + 1, typed.len);
		foreach (&field : owner.fields) offer(field.name, 5, about_field(owner, field), field.token, place);
		return;
	}
	// `:name`: the methods are offered once the program is lowered, which knows the type on the stack.
	if (lead == 1 && typed[0] == ':')
	{
		self.complete_methods(edited(place, 1, typed.len));
		return;
	}
	place = edited(place, 0, typed.len);
	foreach (name : self.locals.tkeys()) offer(name, 6, self.about(self.locals.get_ref(name)!!), null, place);
	foreach (name : self.symbols.tkeys())
	{
		if (self.locals.has_key(name)) continue;
		// Every name in full: a private one only where it is seen.
		Symbol* symbol = self.symbols.get_ref(name)!!;
		if (symbol.parameter && symbol.kind == TYPE) symbol = self.symbol_of(symbol.type);
		if (symbol.is_private && !self.inside(symbol.space)) continue;
		int kind;
		switch (symbol.kind)
		{
			case FUNCTION: kind = 3;
			case GENERIC:  kind = 3;
			case GENERIC_TYPE: kind = 22;
			case NAMESPACE: kind = 9;
			case PACK:     kind = 25;
			case MACRO:    kind = 15;
			case CONST:    kind = 21;
			case MEMORY:   kind = 6;
			case BINDING:  kind = 6;
			case TYPE:     kind = symbol.type.info().enumeration ? 13 : 22;
		}
		offer(name, kind, self.about(symbol), symbol.token, place);
	}
	foreach (keyword : Keyword::values) offer(keyword.word, 14, code_block(keyword.word, "keyword"), null, place);
	foreach (intrinsic : Intrinsic::values) if (intrinsic != AT) offer(intrinsic.word, 24, code_block(intrinsic.word, "intrinsic"), null, place);
}

fn String about_model_method(Symbol* model, ModelMethod* wanted)
{
	return code_block(string::tformat("fn %s:%s", model.name, wanted.name), string::tformat("stack: `%s`, a method of the model `%s`", stack_effect(&wanted.signature), model.name));
}

// What a candidate of `:` belongs to, to keep those of the type on the stack.
enum Owner
{
	TYPE,     // The methods of `type`, whose receiver is a pointer when `pointer`.
	GENERIC,  // Those of the instances of the generic type `origin`.
	MODEL,    // Those of a value of `model`.
	VA,       // Those of `va_list`, and `:as` of a model.
	BUILT_IN, // Those of every model.
}

struct Candidate
{
	String   name;
	String   owner;
	Token*   token;
	Owner    kind;
	DataType type;
	bool     pointer;
	String   origin;
	Symbol*  model;
}

// The receiver of the call under the cursor, seen while the program is lowered.
struct Receiver
{
	bool     known;
	DataType type;
	bool     pointer;
	Symbol*  model;   // The model of a value of a model.
}

// The `:` under the cursor, the methods it may call, and where the completion goes.
Token* method_token;
List{Candidate} candidates;
Loc method_place;
Receiver receiver;

<*
 The methods that `:` may call: those of the types, also of the generic types and the models, a private one only
 in its namespace, and those of `va_list` and of the models; `offer_methods` keeps those of the type on the stack.
*>
fn void Parser.complete_methods(&self, Loc place)
{
	method_place = place;
	foreach (&method : self.program.methods)
	{
		if (method.is_private && !self.inside(method.space)) continue;
		candidates.push({ method.name, string::tformat("`%s`", method.type.label()), method.function.token, TYPE, method.type, method.pointer, "", null });
	}
	foreach (key : self.generics.tkeys())
	{
		sz? colon = key.rindex_of(":");
		if (catch colon) continue;
		if (colon == 0 || key[colon - 1] == ':') continue;
		Symbol*? declared = self.symbols.get_ref(key);
		if (try declared) if (declared.is_private && !self.inside(declared.space)) continue;
		candidates.push({ key[colon + 1..], string::tformat("`%s`", key[:colon]), self.generics.get(key)!!.name, GENERIC, NO_TYPE, false, key[:colon], null });
	}
	foreach (name : self.symbols.tkeys())
	{
		Symbol* symbol = self.symbols.get_ref(name)!!;
		if (symbol.kind != TYPE || !symbol.model || name != symbol.name) continue;
		foreach (&wanted : symbol.model.methods) candidates.push({ wanted.name, string::tformat("the model `%s`", name), wanted.token, MODEL, NO_TYPE, false, "", symbol });
	}
	foreach (method : VA_METHODS) candidates.push({ method, "`va_list`", null, VA, NO_TYPE, false, "", null });
	foreach (method : MODEL_BUILT_IN) candidates.push({ method, "every model", null, BUILT_IN, NO_TYPE, false, "", null });
}

<*
 Whether `:<candidate>` can be called on the receiver under the cursor, as `call_method` would choose it.
*>
fn bool Candidate.fits(&self)
{
	if (!receiver.known) return true;
	Symbol* owner = receiver.type.info().symbol;
	switch (self.kind)
	{
		case TYPE:     return !receiver.model && self.type == receiver.type && self.pointer == receiver.pointer;
		case GENERIC:  return !receiver.model && owner && owner.origin && owner.origin.full == self.origin;
		case MODEL:    return receiver.model == self.model;
		case VA:       return receiver.model ? self.name == "as" : receiver.type == VA_LIST && !receiver.pointer;
		case BUILT_IN: return receiver.model != null;
	}
}

<*
 The candidates that fit the receiver under the cursor, all of them when it is not known, each name once with
 the types that have it.
*>
fn void offer_methods()
{
	List{String} names;
	names.tinit();
	List{DString} owners;
	owners.tinit();
	List{Token*} tokens;
	tokens.tinit();
	foreach (&candidate : candidates) if (candidate.fits()) add_method(&names, &owners, &tokens, candidate.name, candidate.owner, candidate.token);
	foreach (i, name : names) offer(name, 2, code_block(string::tformat(":%s", name), string::tformat("a method of %s", owners[i].str_view())), tokens[i], method_place);
}

fn void add_method(List{String}* names, List{DString}* owners, List{Token*}* tokens, String name, String owner, Token* token)
{
	foreach (i, known : *names)
	{
		if (known != name) continue;
		if (!(*owners)[i].str_view().contains(owner)) (*owners)[i].appendf(", %s", owner);
		return;
	}
	DString text;
	text.tinit();
	text.append(owner);
	names.push(name);
	owners.push(text);
	tokens.push(token);
}

<*
 The part of the word from byte `start` to byte `end` of `place`, which a completion replaces.
*>
fn Loc edited(Loc place, sz start, sz end)
{
	place.col += (int)start;
	place.len = (int)(end - start);
	return place;
}

<*
 The struct or union reached by `name.member…`, through pointers.
*>
fn Symbol*? Parser.path_type(&self, String path)
{
	String[] parts = path.tsplit(".");
	Symbol*? start = self.locals.get_ref(parts[0]) ?? self.lookup(parts[0]);
	if (catch start) return NOT_FOUND~;
	if (!start.declared) return NOT_FOUND~;
	DataType type = start.declared.type;
	foreach (part : parts[1..])
	{
		if (type.is_typed_pointer()) type = type.pointee();
		if (!type.has_fields()) return NOT_FOUND~;
		Field* found;
		foreach (&field : type.info().symbol.fields) if (field.name == part) found = field;
		if (!found) return NOT_FOUND~;
		type = found.type;
	}
	if (type.is_typed_pointer()) type = type.pointee();
	if (!type.has_fields() || !type.info().symbol) return NOT_FOUND~;
	return type.info().symbol;
}

<*
 Adds a completion. `definition` gives the comment that documents it.
*>
fn void offer(String label, int kind, String info, Token* definition, Loc place)
{
	// The code line of `info`, made by code_block.
	String detail = info[10..];
	if (try end = detail.index_of("\n```")) detail = detail[:end];
	String doc = info;
	// shortcut: the documentation of every name is read now, one file split per name; use completionItem/resolve if it gets slow.
	if (definition)
	{
		String comment = doc_comment(definition.loc);
		if (comment.len) doc = string::tformat("%s\n\n---\n\n%s", info, comment);
	}
	completions.push(string::tformat(`{"label":%s,"kind":%d,"detail":%s,"documentation":{"kind":"markdown","value":%s},"textEdit":{"range":%s,"newText":%s}}`,
		json_string(label), kind, json_string(detail), json_string(doc), range_json(place), json_string(label)));
}

<*
 The completions of the path of `addin` under the cursor: the files and directories where it is searched,
 and the names of the dependencies of the project before the first `/`.
*>
fn void Parser.complete_include(&self, Token* name)
{
	Cursor* at = completion_point;
	// The string before the cursor: the location starts at its quote.
	String typed = name.str[:min((sz)(at.col - name.loc.col - 1), name.str.len)];
	sz start = (typed.rindex_of_char('/') ?? -1) + 1;
	Loc place = edited({ at.file, at.line, name.loc.col + 1, 0 }, start, typed.len);
	Token probe = *name;
	probe.str = start ? typed : "";
	String file;
	Package* owner;
	String[] directories = self.directories(&probe, &file, &owner);
	String inside = start ? (file.path_tdirname() ?? "") : "";
	if (inside == ".") inside = "";
	List{String} seen;
	seen.tinit();
	foreach (directory : directories)
	{
		String listed = inside.len ? string::tformat("%s/%s", directory, inside) : directory;
		PathList? entries = path::ls(tmem, path::tnew(listed) ?? path::tnew(".")!!);
		if (catch entries) continue;
		foreach (entry : entries)
		{
			String base = entry.basename();
			String full = string::tformat("%s/%s", listed, base);
			String label = file::is_dir(full) ? string::tformat("%s/", base) : base.ends_with(FILE_EXT) ? base[:base.len - FILE_EXT.len] : "";
			if (!label.len || base.starts_with(".") || seen.contains(label)) continue;
			seen.push(label);
			offer(label, label.ends_with("/") ? 19 : 17, code_block(string::tformat("addin \"%s%s\"", typed[:start], label), full), null, place);
		}
	}
	Package* package = self.packages.get(name.loc.file) ?? self.options.package;
	if (start || !package) return;
	foreach (dependency : package.dependencies)
	{
		offer(dependency.name, 9, code_block(string::tformat("addin \"%s\"", dependency.name), string::tformat("the library of the dependency `%s`, %s", dependency.name, dependency.package.root)), null, place);
	}
}

const String[] DEPENDENCY_SETTINGS = { "path", "git", "tag", "branch", "commit", "version" };

<*
 The completions in `project.phrt`: the blocks outside of one, the settings inside.
*>
fn String project_completion(Cursor cursor)
{
	String source = open_document(cursor.file) ?? (String)(file::load_temp(cursor.file) ?? "");
	String[] lines = source.tsplit("\n");
	DString before;
	before.tinit();
	foreach (i, line : lines[:min(cursor.line, (int)lines.len)])
	{
		String text = i == (sz)(cursor.line - 1) ? line[:min((sz)cursor.col - 1, line.len)] : line;
		if (try comment = text.index_of("//")) text = text[:comment];
		before.appendf("%s\n", text);
	}
	// shortcut: words are split on spaces, so a string with a space in it counts as several; lex the file if that matters.
	List{String} found;
	found.tinit();
	foreach (word : before.str_view().treplace("\n", " ").treplace("\t", " ").tsplit(" ")) if (word.len) found.push(word);
	String[] words = found.array_view();
	String typed = before.len() > 1 && !before.str_view()[before.len() - 2].is_space() && words.len ? words[^1] : "";
	if (typed.len) words = words[:^1];
	String block;
	// The blocks of the code of a `define`, whose `end` do not close the block of the project.
	int nested;
	foreach (word : words)
	{
		Keyword? keyword = find_keyword(word);
		if (word == "end")
		{
			if (!nested) block = "";
			if (nested) nested--;
			continue;
		}
		if (block.len && @ok(keyword) && opens_block(keyword!!)) nested++;
		if (!block.len && array::contains(PROJECT_BLOCKS, word)) block = word;
	}
	if (nested) return "[]";
	completions.tinit();
	String previous = words.len ? words[^1] : "";
	// After a word that takes a value.
	bool value = array::contains(PROJECT_BLOCKS, previous) || (block.len && (array::contains(PROJECT_SETTINGS, previous) || array::contains(DEPENDENCY_SETTINGS, previous)) && previous != "unsafe_arrays");
	Loc place = { cursor.file, cursor.line, cursor.col - (int)typed.len, (int)typed.len };
	if (!value)
	{
		String[] offered = !block.len ? PROJECT_BLOCKS : block == "dependency" ? DEPENDENCY_SETTINGS : PROJECT_SETTINGS;
		foreach (word : offered)
		{
			if (word == "version" && block != "project") continue;
			offer(word, 14, code_block(word, block.len ? "setting" : "block"), null, place);
		}
		if (block.len) offer("end", 14, code_block("end", "keyword"), null, place);
	}
	return string::tformat("[%s]", string::join(tmem, completions.array_view(), ","));
}
