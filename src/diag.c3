module thrust;
import std::io, std::os, std::os::env, std::collections, std::sort, libc;

const int MAX_EXPANSION_NOTES = 10;
const int DEFAULT_ERROR_LIMIT = 20;
const String RESET = "\e[0m";
const String BOLD = "\e[1m";

enum Severity : char (String label, String color)
{
	ERROR   { "ERROR", "\e[1;31m" },
	WARNING { "WARNING", "\e[1;33m" },
	NOTE    { "NOTE", "\e[1;36m" },
	HELP    { "HELP", "\e[1;32m" },
}

fn bool Severity.attached(self) => self == NOTE || self == HELP;

<*
 A message of the compiler. The notes and helps of an error or a warning follow it in
 `diagnostics`. A diagnostic without a file has no position.
*>
struct Diagnostic
{
	Severity severity;
	Loc      loc;
	String   code;    // The id of its code, empty for notes, helps and internal errors.
	String   message;
}

<*
 The diagnostics of one compilation and the text of the files it read, in memory of its own: they stay valid
 when the temporary memory is freed, until the next compilation begins.
*>
struct Compilation
{
	DynamicArenaAllocator   memory;
	List{Diagnostic}        diagnostics;
	HashMap{String, String} sources;     // To print the line of an error.
	JmpBuf*                 recovery;    // Where `abort_compilation` resumes after an error, null to stop.
	int                     error_limit; // The errors after which the compilation stops, 0 for no limit.
}

// The compilation going on, or the last one.
Compilation* compilation;

fn void first_compilation() @init => begin_compilation(DEFAULT_ERROR_LIMIT);

<*
 Frees the last compilation and begins a new one, `parse_source` at the start of every program.
*>
fn void begin_compilation(int limit)
{
	// It outlives the calls that make it, until the next one: the tests do not count it as their leak.
	Allocator system = &allocators::LIBC_ALLOCATOR;
	if (compilation)
	{
		compilation.memory.free();
		alloc::free(system, compilation);
	}
	compilation = alloc::new(system, Compilation);
	compilation.memory.init(system, 64 * 1024);
	compilation.diagnostics.init(&compilation.memory);
	compilation.sources.init(&compilation.memory);
	compilation.error_limit = limit;
}

<*
 Keeps `diagnostic`, with a copy of its texts.
*>
fn void Compilation.add(&self, Diagnostic diagnostic)
{
	diagnostic.loc.file = diagnostic.loc.file.copy(&self.memory);
	diagnostic.message = diagnostic.message.copy(&self.memory);
	self.diagnostics.push(diagnostic);
}

fn void Compilation.add_source(&self, String file, String text) => self.sources.set(file, text.copy(&self.memory));

<*
 Copies of the diagnostics in temporary memory, to keep after the compilation.
*>
fn Diagnostic[] Compilation.copy_diagnostics(&self)
{
	Diagnostic[] copies = mem::talloc_array(Diagnostic, self.diagnostics.len());
	foreach (i, diagnostic : self.diagnostics)
	{
		copies[i] = diagnostic;
		copies[i].loc.file = diagnostic.loc.file.tcopy();
		copies[i].message = diagnostic.message.tcopy();
	}
	return copies;
}


fn sz count(Severity severity)
{
	sz total;
	foreach (diagnostic : compilation.diagnostics) if (diagnostic.severity == severity) total++;
	return total;
}

fn bool has_errors() => count(ERROR) > 0;

fn bool colors_on(File* file) => file.isatty() && !(env::tget_var("NO_COLOR") ?? "").len;

fn bool colored() => colors_on(io::stderr());

fn String paint(String text, String color) => colored() ? string::tformat("%s%s%s", color, text, RESET) : text;

fn void emit(Severity severity, Loc loc, String code, String fmt, args...)
{
	if (severity == ERROR && compilation.error_limit && count(ERROR) == compilation.error_limit)
	{
		// The editor keeps the errors found so far.
		if (bailout) libc::longjmp(bailout, 1);
		print_sorted();
		io::eprintfn("%s too many errors, stopping now (use --error-limit to raise the limit of %d)", paint("[NOTE]", Severity.NOTE.color), compilation.error_limit);
		print_summary();
		os::exit(1);
	}
	compilation.add({ severity, loc, code, string::tformat(fmt, ...args) });
}

fn void print_diagnostic(Diagnostic* diagnostic)
{
	Loc loc = diagnostic.loc;
	String label = diagnostic.code.len ? string::tformat("%s %s", diagnostic.severity.label, diagnostic.code) : diagnostic.severity.label;
	String tag = paint(string::tformat("[%s]", label), diagnostic.severity.color);
	if (!loc.file.len)
	{
		io::eprintfn("%s %s", tag, diagnostic.message);
		return;
	}
	String where = paint(string::tformat("%s:%d:%d", loc.file, loc.line, loc.col), BOLD);
	io::eprintfn("%s %s => %s", tag, where, diagnostic.message);
	if (diagnostic.severity != NOTE) excerpt(loc, diagnostic.severity.color);
}

struct Group
{
	sz  first; // the error or warning in `diagnostics`, its notes follow it
	sz  file;  // files are ordered as their first diagnostic
	Loc loc;
}

fn int order(long a, long b) => a < b ? -1 : (a > b ? 1 : 0);

fn int compare_groups(Group a, Group b)
{
	int by = order(a.file, b.file);
	if (!by) by = order(a.loc.line, b.loc.line);
	if (!by) by = order(a.loc.col, b.loc.col);
	return by ? by : order(a.first, b.first);
}

<*
 Prints the errors and warnings ordered by file and position, each with its notes.
*>
fn void print_sorted()
{
	List{Group} groups;
	groups.tinit();
	List{String} files;
	files.tinit();
	foreach (i, diagnostic : compilation.diagnostics)
	{
		if (diagnostic.severity.attached() && i) continue;
		sz rank = files.len();
		foreach (j, file : files)
		{
			if (file != diagnostic.loc.file) continue;
			rank = j;
			break;
		}
		if (rank == files.len()) files.push(diagnostic.loc.file);
		groups.push({ i, rank, diagnostic.loc });
	}
	quicksort(&groups, &compare_groups);
	foreach (group : groups)
	{
		print_diagnostic(&compilation.diagnostics[group.first]);
		for (sz i = group.first + 1; i < compilation.diagnostics.len() && compilation.diagnostics[i].severity.attached(); i++) print_diagnostic(&compilation.diagnostics[i]);
	}
}

<*
 Prints the line of `loc` and marks its token with `^~~`. Columns count bytes, the
 padding and the mark count characters so that they stay aligned with UTF-8 text.
*>
fn void excerpt(Loc loc, String color)
{
	String? source = compilation.sources.get(loc.file);
	if (catch source) return;
	if (loc.line < 1 || loc.len < 1) return; // a whole file, or a word that the compiler made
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

<*
 The number of single character insertions, deletions, substitutions and swaps of two
 neighbours that turn `a` into `b`: `lenght` is one edit away from `length`.
*>
fn sz edit_distance(String a, String b)
{
	sz width = b.len + 1;
	sz[] d = mem::talloc_array(sz, (a.len + 1) * width);
	for (sz i = 0; i <= a.len; i++)
	{
		for (sz j = 0; j <= b.len; j++)
		{
			if (!i || !j)
			{
				d[i * width + j] = i + j;
				continue;
			}
			sz cost = a[i - 1] == b[j - 1] ? 0 : 1;
			sz best = min(d[(i - 1) * width + j] + 1, d[i * width + j - 1] + 1, d[(i - 1) * width + j - 1] + cost);
			if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]) best = min(best, d[(i - 2) * width + j - 2] + 1);
			d[i * width + j] = best;
		}
	}
	return d[a.len * width + b.len];
}

<*
 Finds the name the closest to `word` among `names`: at most 2 edits, fewer for short words,
 and never as many edits as letters (`x` is one edit away from any other letter).
 Equally close names are taken in alphabetical order, so that the answer does not depend on hashing.
*>
fn String? closest(String word, String[] names)
{
	sz best = min(max(word.len / 3, 1), 2, word.len - 1) + 1;
	String found;
	foreach (name : names)
	{
		if (name == word || !name.len) continue;
		sz distance = edit_distance(word, name);
		if (distance < best || (distance == best && found.len && name.compare_to(found) < 0))
		{
			best = distance;
			found = name;
		}
	}
	return found.len ? found : NOT_FOUND~;
}

fn void suggest(String word, String[] names)
{
	if (try name = closest(word, names)) help("did you mean `%s`?", name);
}

fn String plural(sz count, String word) => string::tformat("%d %s%s", count, word, count == 1 ? "" : "s");

<*
 Prints the diagnostics and how many errors and warnings there are, then forgets them.
*>
fn void print_diagnostics()
{
	print_sorted();
	print_summary();
	compilation.diagnostics.clear();
}

<*
 Prints how many errors and warnings the compilation reported, if any.
*>
fn void print_summary()
{
	sz errors = count(ERROR);
	sz warnings = count(WARNING);
	String emitted = warnings ? string::tformat("%s emitted", plural(warnings, "warning")) : "";
	defer print_explain_hint();
	if (!errors)
	{
		if (warnings) io::eprintn(emitted);
		return;
	}
	io::eprintf("aborting due to %s", errors == 1 ? "1 previous error" : string::tformat("%d previous errors", errors));
	io::eprintn(warnings ? string::tformat("; %s", emitted) : "");
}

fn int compare_ids(String a, String b) => a.compare_to(b);

<*
 Points to `--explain` for the codes that the diagnostics have, as rustc does.
*>
fn void print_explain_hint()
{
	List{String} ids;
	ids.tinit();
	Severity severity;
	foreach (diagnostic : compilation.diagnostics)
	{
		if (!diagnostic.code.len || ids.contains(diagnostic.code)) continue;
		ids.push(diagnostic.code);
		severity = diagnostic.severity;
	}
	if (!ids.len()) return;
	quicksort(&ids, &compare_ids);
	if (ids.len() == 1)
	{
		io::eprintfn("For more information about this %s, try `thrust --explain %s`.", severity == ERROR ? "error" : "warning", ids[0]);
		return;
	}
	io::eprintfn("Some of these have detailed explanations: %s.", string::tjoin(ids.array_view(), ", "));
	io::eprintfn("For more information about one of them, try `thrust --explain %s`.", ids[0]);
}

<*
 Leaves the current function or definition after an error, at the point that `Compilation.recovery`
 names, or stops the compilation when there is none.
*>
fn void abort_compilation() @noreturn
{
	if (compilation.recovery) libc::longjmp(compilation.recovery, 1);
	if (bailout) libc::longjmp(bailout, 1);
	print_diagnostics();
	os::exit(1);
}

fn void note(Loc loc, String fmt, args...) => emit(NOTE, loc, "", fmt, ...args);

fn void help(String fmt, args...) => emit(HELP, {}, "", fmt, ...args);

fn void warn(Token* token, Code code, String fmt, args...) => emit(WARNING, token.loc, code.id, fmt, ...args);

fn void report_at(Loc loc, Code code, String fmt, args...) => emit(ERROR, loc, code.id, fmt, ...args);

<*
 A check of the compiler itself failed: no program should get there, so it has no code.
*>
fn void internal_error(Token* token, String fmt, args...) @noreturn
{
	emit(ERROR, token.loc, "", "internal error: %s", string::tformat(fmt, ...args));
	help("this is a bug of the compiler, please report it with the program that causes it");
	abort_compilation();
}

fn void report(Token* token, Code code, String fmt, args...)
{
	report_at(token.loc, code, fmt, ...args);
	int shown;
	for (Token* from = token.from; from; from = from.from)
	{
		if (shown++ == MAX_EXPANSION_NOTES)
		{
			int hidden;
			for (; from; from = from.from) hidden++;
			note({}, "%d more expansions are not shown", hidden);
			break;
		}
		note(from.loc, from.instance ? "instantiated from `%s`" : "expanded from `%s`", from.text);
	}
}

fn void fail(Token* token, Code code, String fmt, args...) @noreturn
{
	report(token, code, fmt, ...args);
	abort_compilation();
}

fn void fail_at(Loc loc, Code code, String fmt, args...) @noreturn
{
	report_at(loc, code, fmt, ...args);
	abort_compilation();
}

fn void die(String fmt, args...) @noreturn
{
	if (bailout)
	{
		compilation.add({ ERROR, {}, "", string::tformat(fmt, ...args) });
		libc::longjmp(bailout, 1);
	}
	print_sorted();
	io::eprintf("%s ", paint("[ERROR]", Severity.ERROR.color));
	io::eprintfn(fmt, ...args);
	os::exit(1);
}
