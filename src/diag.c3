module thrust;
import std::io, std::os, std::os::env, std::collections;

const int MAX_EXPANSION_NOTES = 10;
const String RESET = "\e[0m";
const String BOLD = "\e[1m";

enum Severity : char (String label, String color)
{
	ERROR   { "ERROR", "\e[1;31m" },
	WARNING { "WARNING", "\e[1;33m" },
	NOTE    { "NOTE", "\e[1;36m" },
}

<*
 A message of the compiler. The notes of an error or a warning follow it in `diagnostics`.
*>
struct Diagnostic
{
	Severity severity;
	Loc      loc;
	String   message;
}

// In temporary memory, emptied by `parse_source` at the start of every compilation.
// shortcut: only valid inside one compilation, own them in a session object when --lsp keeps several.
List{Diagnostic} diagnostics;
// The text of every file read by the current compilation, to print the line of an error.
HashMap{String, String} sources;

fn void reset_diagnostics()
{
	diagnostics = {};
	sources = {};
}

fn bool colored() => io::stderr().isatty() && !(env::tget_var("NO_COLOR") ?? "").len;

fn String paint(String text, String color) => colored() ? string::tformat("%s%s%s", color, text, RESET) : text;

fn void emit(Severity severity, Loc loc, String fmt, args...)
{
	Diagnostic diagnostic = { severity, loc, string::tformat(fmt, ...args) };
	diagnostics.push(diagnostic);
	String tag = paint(string::tformat("[%s]", severity.label), severity.color);
	String where = paint(string::tformat("%s:%d:%d", loc.file, loc.line, loc.col), BOLD);
	io::eprintfn("%s %s => %s", tag, where, diagnostic.message);
	if (severity != NOTE) excerpt(loc, severity.color);
}

<*
 Prints the line of `loc` and marks its token with `^~~`. Columns count bytes, the
 padding and the mark count characters so that they stay aligned with UTF-8 text.
*>
fn void excerpt(Loc loc, String color)
{
	String? source = sources.get(loc.file);
	if (catch source) return;
	if (loc.line < 1) return;
	for (int line = 1; line < loc.line; line++)
	{
		sz? next = source.index_of_char('\n');
		if (catch next) return;
		source = source[next + 1..];
	}
	String text = source;
	if (try end = text.index_of_char('\n')) text = text[:end];
	sz col = min((sz)loc.col - 1, text.len);
	sz stop = min(col + max((sz)loc.len, 1), text.len);
	DString pad;
	pad.init(tmem);
	foreach (c : text[:col]) if ((c & 0xC0) != 0x80) pad.append_char(c == '\t' ? '\t' : ' ');
	DString mark;
	mark.init(tmem);
	foreach (c : text[col:stop - col]) if ((c & 0xC0) != 0x80) mark.append_char(mark.len() ? '~' : '^');
	if (!mark.len()) mark.append_char('^');
	io::eprintfn("%5d | %s", loc.line, text);
	io::eprintfn("      | %s%s", pad.str_view(), paint(mark.str_view(), color));
}

fn String plural(sz count, String word) => string::tformat("%d %s%s", count, word, count == 1 ? "" : "s");

<*
 Prints how many errors and warnings the compilation reported, if any.
*>
fn void print_summary()
{
	sz errors;
	sz warnings;
	foreach (diagnostic : diagnostics)
	{
		if (diagnostic.severity == ERROR) errors++;
		if (diagnostic.severity == WARNING) warnings++;
	}
	List{String} parts;
	parts.tinit();
	if (errors) parts.push(plural(errors, "error"));
	if (warnings) parts.push(plural(warnings, "warning"));
	if (parts.len()) io::eprintn(string::tjoin(parts.array_view(), ", "));
}

fn void abort_compilation() @noreturn
{
	print_summary();
	os::exit(1);
}

fn void note(Loc loc, String fmt, args...) => emit(NOTE, loc, fmt, ...args);

fn void warn(Token* token, String fmt, args...) => emit(WARNING, token.loc, fmt, ...args);

fn void report_at(Loc loc, String fmt, args...) => emit(ERROR, loc, fmt, ...args);

fn void report(Token* token, String fmt, args...)
{
	report_at(token.loc, fmt, ...args);
	int shown;
	for (Token* from = token.from; from; from = from.from)
	{
		if (shown++ == MAX_EXPANSION_NOTES)
		{
			io::eprintn("...\n... too many expansions ...\n...");
			break;
		}
		note(from.loc, "expanded from `%s`", from.text);
	}
}

fn void fail(Token* token, String fmt, args...) @noreturn
{
	report(token, fmt, ...args);
	abort_compilation();
}

fn void fail_at(Loc loc, String fmt, args...) @noreturn
{
	report_at(loc, fmt, ...args);
	abort_compilation();
}

fn void die(String fmt, args...) @noreturn
{
	io::eprintf("%s ", paint("[ERROR]", Severity.ERROR.color));
	io::eprintfn(fmt, ...args);
	os::exit(1);
}
