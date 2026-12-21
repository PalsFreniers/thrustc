module thrust;
import std::collections, std::io::path, std::os;

const int VERSION_MAJOR = 0;
const int VERSION_MINOR = 1;
const int VERSION_PATCH = 0;

struct Conditional
{
	Token* opener;
	bool   taken;
	bool   else_seen;
}

enum InlineMode : char
{
	AUTOMATIC,
	ALWAYS,
	NEVER,
}

struct Pending
{
	Token*     token;
	String     deprecated;
	String     export_name;
	bool       internal;
	InlineMode inline_mode;
	int        pack;
	bool       caller_place;  // The last parameter, a `str`, is the place of the call.
	bool       noreturn;
	Token*[8]  given;         // The first of each pragma of `DECLARATION_PRAGMAS`, for those given twice.
}

// The pragmas that apply to the next declaration.
const String[] DECLARATION_PRAGMAS = { "deprecated", "inline", "noinline", "export", "internal", "pack", "caller_place", "noreturn" };

fn bool Pending.active(&self) => self.deprecated.len || self.export_name.len || self.internal || self.inline_mode != AUTOMATIC || self.pack || self.caller_place || self.noreturn;

struct Stream
{
	List{Token*} tokens;
	Lexer*       lexer;
	Names        names;  // Those of the file that includes it, given back at its end.
}

extern fn ZString realpath(ZString path, char* resolved) @cname("realpath");

<*
 `file` with its links followed, as an absolute path; only absolute when it does not exist.
*>
fn String canonical_path(String file)
{
	$if !env::WIN32:
		char[4096] buffer;
		// shortcut: a file not yet written keeps the links of its directories, until a new file in a linked folder matters.
		if (realpath(file.zstr_tcopy(), &buffer)) return ((ZString)&buffer).str_view().tcopy();
	$endif
	if (try absolute = path::tnew(file)!!.absolute(tmem)) return (String)absolute;
	return file;
}

fn Stream* Parser.push_buffer(&self, Token*[] tokens)
{
	Stream* stream = mem::tnew(Stream);
	foreach_r (token : tokens) stream.tokens.push(token);
	self.streams.push(stream);
	return stream;
}

fn void Parser.push_file(&self, String file, String source, Token* from = null)
{
	String canonical = canonical_path(file);
	Stream* stream = mem::tnew(Stream);
	compilation.add_source(file, source);
	stream.lexer = new_lexer(file, source, canonical, from);
	self.enter_file(stream);
	self.streams.push(stream);
}

<*
 The next token of the program, whatever its origin: macro expansions and files are
 read lazily so that directives see the symbols defined before them.
*>
fn Token*? Parser.next(&self)
{
	while (self.streams.len() > 0)
	{
		Stream* stream = self.streams[self.streams.len() - 1];
		if (stream.lexer)
		{
			Token* token = self.read(stream.lexer);
			if (token && completion_point) self.notice(token);
			if (token) return self.last = self.track(token);
			self.finish_file(stream.lexer);
			self.streams.pop()!!;
			self.leave_file(stream);
			continue;
		}
		else if (try token = stream.tokens.pop())
		{
			if (token.kind != MARK) return self.last = token;
			if (token.bound)
			{
				self.bind_name(token.text, token.bound);
			}
			else
			{
				self.unbind(self.bound.len() - 1);
			}
			continue;
		}
		self.streams.pop()!!;
	}
	return MISSING~;
}

<*
 Counts the blocks that the words of the files leave open, whoever reads them, so that
 `recover` finds the end of a definition. Replayed words (macros, unread) are not counted.
*>
fn Token* Parser.track(&self, Token* token)
{
	if (token.kind != KEYWORD) return token;
	if (opens_block(token.keyword)) self.depth++;
	if (token.keyword == END && self.depth > 0) self.depth--;
	return token;
}

fn Token* Parser.read(&self, Lexer* lexer)
{
	while (true)
	{
		Token* token = lexer.next();
		if (!token) return null;
		if (token.first && is_directive(token.text))
		{
			self.directive(lexer, token);
			continue;
		}
		if (lexer.from)
		{
			token.from = lexer.from;
			token.depth = lexer.from.depth + 1;
		}
		return token;
	}
}

fn void Parser.finish_file(&self, Lexer* lexer)
{
	if (lexer.conditionals.len() > 0)
	{
		self.unclosed(lexer, lexer.conditionals[lexer.conditionals.len() - 1].opener);
	}
	if (lexer.saved_limit >= 0) self.expansion_limit = lexer.saved_limit;
}

fn void Parser.unclosed(&self, Lexer* lexer, Token* opener) @noreturn
{
	lexer.conditionals.clear(); // reported once, the compilation goes on after it
	report(opener, UNCLOSED_CONDITION, "unclosed `%s`", opener.text);
	help("close it with `#end` in the same file");
	abort_compilation();
}

fn bool Parser.defined(&self, String name)
{
	return self.locals.has_key(name) || self.symbols.has_key(name) || self.defines.has_key(name) || self.has_enumerator(name);
}

fn List{Token*} Parser.line_tokens(&self, Lexer* lexer)
{
	List{Token*} line;
	while (Token* token = lexer.next(true)) line.push(token);
	return line;
}

fn Token* Parser.name_on_line(&self, Lexer* lexer, Token* directive)
{
	List{Token*} line = self.line_tokens(lexer);
	if (line.len() == 0) fail(directive, DIRECTIVE_NAME, "`%s` expects a name", directive.text);
	if (line[0].kind != WORD) fail(line[0], DIRECTIVE_NAME, "`%s` expects a name but found %s", directive.text, line[0].kind.label);
	if (line.len() > 1)
	{
		report(line[1], DIRECTIVE_EXTRA, "unexpected token after the name in `%s`", directive.text);
		help("`%s` tests one name, use `#if` to test an expression", directive.text);
		abort_compilation();
	}
	return line[0];
}

fn void Parser.no_more(&self, Lexer* lexer, Token* directive)
{
	Token* extra = lexer.next(true);
	if (extra)
	{
		report(extra, DIRECTIVE_EXTRA, "unexpected token after `%s`", directive.text);
		help("`%s` stands alone on its line, move the rest to the next line", directive.text);
		abort_compilation();
	}
}

<*
 Evaluates the rest of the line as a compile time expression. The line is closed with a
 synthetic `end`, so that the evaluator used by `const` and `static_assert` can be reused.
*>
fn bool Parser.condition(&self, Lexer* lexer, Token* directive)
{
	List{Token*} line = self.line_tokens(lexer);
	if (line.len() == 0)
	{
		report(directive, DIRECTIVE_EXPRESSION, "`%s` expects an expression", directive.text);
		help("write a condition on the same line, for example `%s BITS 64 =`", directive.text);
		abort_compilation();
	}
	line.push(directive.like(KEYWORD, "end", END));
	Stream* buffer = self.push_buffer(line.array_view());
	Cell value = self.eval(directive);
	while (self.streams.len() > 0 && self.streams[self.streams.len() - 1] != buffer)
	{
		Stream* top = self.streams[self.streams.len() - 1];
		if (top.tokens.len() > 0) self.extra_in_condition(top.tokens[top.tokens.len() - 1], directive);
		self.streams.pop()!!;
	}
	if (buffer.tokens.len() > 0) self.extra_in_condition(buffer.tokens[buffer.tokens.len() - 1], directive);
	self.streams.pop()!!;
	if (value.type != BOOL)
	{
		report(directive, CONDITION_TYPE, "the condition of `%s` must be a bool but it is of type `%s`", directive.text, value.type.label());
		help("compare the value to get a `bool`, for example `%s VALUE 0 !=`", directive.text);
		abort_compilation();
	}
	return value.value != 0;
}

fn void Parser.extra_in_condition(&self, Token* token, Token* directive) @noreturn
{
	report(token, CONDITION_EXTRA, "unexpected token in the condition of `%s`", directive.text);
	help("an `end` closes the condition, remove the words after it");
	abort_compilation();
}

fn bool Parser.test(&self, Lexer* lexer, Token* directive)
{
	switch (directive.text)
	{
		case "#ifdef": case "#elifdef":   return self.defined(self.name_on_line(lexer, directive).text);
		case "#ifndef": case "#elifndef": return !self.defined(self.name_on_line(lexer, directive).text);
		default:                          return self.condition(lexer, directive);
	}
}

fn Conditional* Parser.frame_of(&self, Lexer* lexer, Token* directive)
{
	if (lexer.conditionals.len() == 0)
	{
		report(directive, UNMATCHED_DIRECTIVE, "`%s` without a matching `#if`", directive.text);
		help("a condition opens and closes in the same file, open it with `#if`, `#ifdef` or `#ifndef`");
		abort_compilation();
	}
	return &lexer.conditionals[lexer.conditionals.len() - 1];
}

fn void Parser.check_order(&self, Conditional* frame, Token* directive)
{
	if (directive.text == "#else")
	{
		if (frame.else_seen) self.after_else(directive);
		frame.else_seen = true;
	}
	else if (frame.else_seen)
	{
		self.after_else(directive);
	}
}

fn void Parser.after_else(&self, Token* directive) @noreturn
{
	report(directive, BRANCH_AFTER_ELSE, "`%s` after `#else`", directive.text);
	help("`#else` is the last branch of a condition, put the other branches before it");
	abort_compilation();
}

fn void Parser.close(&self, Lexer* lexer, Token* directive)
{
	self.frame_of(lexer, directive);
	self.no_more(lexer, directive);
	lexer.conditionals.pop()!!;
}

<*
 Skips raw text up to the branch that must be read, or past the final `#end`.
 Nothing in a skipped branch is lexed, and conditions are only evaluated while no branch was taken.
*>
fn void Parser.skip(&self, Lexer* lexer)
{
	int depth;
	while (true)
	{
		Conditional* frame = self.frame_of(lexer, null);
		Token* directive = lexer.next_directive();
		if (!directive) self.unclosed(lexer, frame.opener);
		switch (directive.text)
		{
			case "#if": case "#ifdef": case "#ifndef":
				depth++;
			case "#end":
				if (depth == 0)
				{
					self.close(lexer, directive);
					return;
				}
				depth--;
			case "#elif": case "#elifdef": case "#elifndef": case "#else":
				if (depth > 0) continue;
				self.check_order(frame, directive);
				if (directive.text == "#else") self.no_more(lexer, directive);
				if (frame.taken) continue;
				if (directive.text == "#else" || self.test(lexer, directive))
				{
					frame.taken = true;
					return;
				}
			default:
				break;
		}
	}
}

fn void Parser.directive(&self, Lexer* lexer, Token* token)
{
	switch (token.text)
	{
		case "#if": case "#ifdef": case "#ifndef":
			// Opened before the test: after an error in the condition, its `#end` still matches.
			lexer.conditionals.push({ token, true, false });
			if (!self.test(lexer, token))
			{
				lexer.conditionals[lexer.conditionals.len() - 1].taken = false;
				self.skip(lexer);
			}
		case "#elif": case "#elifdef": case "#elifndef": case "#else":
			Conditional* frame = self.frame_of(lexer, token);
			self.check_order(frame, token);
			if (token.text == "#else") self.no_more(lexer, token);
			frame.taken = true;
			self.skip(lexer);
		case "#end":
			self.close(lexer, token);
		case "#error":
			fail(token, ERROR_DIRECTIVE, "%s", self.message(lexer, token));
		case "#warning":
			warn(token, WARNING_DIRECTIVE, "%s", self.message(lexer, token));
		default:
			self.pragma(lexer, token);
	}
}

fn String Parser.message(&self, Lexer* lexer, Token* directive)
{
	List{Token*} line = self.line_tokens(lexer);
	if (line.len() != 1 || line[0].kind != STR)
	{
		report(directive, DIRECTIVE_STRING, "`%s` expects a string", directive.text);
		help("write the message between quotes, for example `%s \"not supported\"`", directive.text);
		abort_compilation();
	}
	return line[0].str;
}

fn Token* Parser.argument(&self, Token* name, List{Token*}* arguments, TokenKind kind, String what)
{
	if (arguments.len() != 1 || (*arguments)[0].kind != kind) self.pragma_usage(name, name, "`#pragma %s` expects %s", what);
	return (*arguments)[0];
}

fn void Parser.no_arguments(&self, Token* name, List{Token*}* arguments)
{
	if (arguments.len() > 0) self.pragma_usage(name, (*arguments)[0], "`#pragma %s` takes no arguments");
}

const String[] PRAGMAS = { "multiple", "deprecated", "link_arg", "inline", "noinline", "export", "internal", "pack", "expansion_limit", "entry", "atinit", "atexit", "caller_place", "noreturn", "keep" };
const String[] PRAGMA_FORMS = { "#pragma multiple", "#pragma deprecated \"message\"", "#pragma link_arg \"argument\"", "#pragma inline", "#pragma noinline", "#pragma export \"symbol\"", "#pragma internal", "#pragma pack 4", "#pragma expansion_limit 100", "#pragma entry start", "#pragma atinit setup 100", "#pragma atexit flush 100", "#pragma caller_place", "#pragma noreturn" };

fn void Parser.pragma_usage(&self, Token* name, Token* at, String fmt, String what = "") @noreturn
{
	report(at, PRAGMA_ARGUMENTS, fmt, name.text, what);
	foreach (i, pragma : PRAGMAS) if (pragma == name.text) help("write it as `%s`", PRAGMA_FORMS[i]);
	abort_compilation();
}

fn void Parser.pragma_name(&self, Token* token, String fmt, args...) @noreturn
{
	report(token, PRAGMA_NAME, fmt, ...args);
	help("the pragmas are `%s`", string::tjoin(PRAGMAS, "`, `"));
	abort_compilation();
}

fn void Parser.pragma(&self, Lexer* lexer, Token* directive)
{
	List{Token*} arguments = self.line_tokens(lexer);
	if (arguments.len() == 0) self.pragma_name(directive, "`#pragma` expects a name");
	Token* name = arguments[0];
	arguments.remove_at(0);
	if (name.kind != WORD) self.pragma_name(name, "`#pragma` expects a name but found %s", name.kind.label);
	if (!self.pending.token) self.pending.token = name;
	foreach (i, pragma : DECLARATION_PRAGMAS)
	{
		if (pragma != name.text) continue;
		Token* first = self.pending.given[i];
		if (!first)
		{
			self.pending.given[i] = name;
			break;
		}
		warn(name, REPEATED_PRAGMA, "`#pragma %s` is already given for this declaration", name.text);
		note(first.loc, "first given here");
		help(i == 0 || i == 3 || i == 5 ? "remove one of them: the last one is used" : "remove one of them, it changes nothing");
	}
	switch (name.text)
	{
		case "multiple":
			self.no_arguments(name, &arguments);
			self.multiple.set(lexer.canonical, true);
		case "deprecated":
			self.pending.deprecated = self.argument(name, &arguments, STR, "a message").str;
		case "link_arg":
			self.program.link_args.push(self.argument(name, &arguments, STR, "an argument").str);
		case "inline":
			self.no_arguments(name, &arguments);
			if (self.pending.inline_mode == NEVER) self.inline_conflict(name, "`#pragma inline` conflicts with `#pragma noinline`");
			self.pending.inline_mode = ALWAYS;
		case "noinline":
			self.no_arguments(name, &arguments);
			if (self.pending.inline_mode == ALWAYS) self.inline_conflict(name, "`#pragma noinline` conflicts with `#pragma inline`");
			self.pending.inline_mode = NEVER;
		case "export":
			Token* symbol = self.argument(name, &arguments, STR, "a symbol name");
			if (!symbol.str.len) self.bad_symbol(symbol, "the symbol name cannot be empty");
			foreach (c : symbol.str) if (!c.is_alnum() && c != '_' && c != '.' && c != '$') self.bad_symbol(symbol, string::tformat("invalid symbol name `%s`", symbol.str));
			self.pending.export_name = symbol.str;
		case "internal":
			self.no_arguments(name, &arguments);
			self.pending.internal = true;
		case "caller_place":
			self.no_arguments(name, &arguments);
			self.pending.caller_place = true;
		case "noreturn":
			self.no_arguments(name, &arguments);
			self.pending.noreturn = true;
		case "pack":
			long alignment = 1;
			if (arguments.len() > 0) alignment = self.argument(name, &arguments, INT, "an alignment").number;
			if (alignment < 1 || alignment > 16 || (alignment & (alignment - 1)) != 0) fail(name, PACK_ALIGNMENT, "the alignment of `#pragma pack` must be 1, 2, 4, 8 or 16");
			self.pending.pack = (int)alignment;
		case "expansion_limit":
			Token* limit = self.argument(name, &arguments, INT, "a number");
			if (limit.number < 1 || limit.number > 2147483647)
			{
				report(limit, EXPANSION_LIMIT_VALUE, "the expansion limit must be a positive number");
				help("write a number from 1 to 2147483647, the default is 1000");
				abort_compilation();
			}
			if (lexer.saved_limit < 0) lexer.saved_limit = self.expansion_limit;
			self.expansion_limit = (int)limit.number;
		case "entry":
			Token* entry = self.argument(name, &arguments, WORD, "a function name");
			if (!self.options.entry_set) self.set_entry(entry.text);
		case "atinit":
		case "atexit":
			if (self.pending.token == name) self.pending.token = null;
			self.hook(name, &arguments);
		case "keep":
			if (self.pending.token == name) self.pending.token = null;
			Token* kept = self.argument(name, &arguments, WORD, "a function name");
			self.hooks.push({ name, kept, 0, self.save_names() });
		default:
			if (self.pending.token == name) self.pending.token = null;
			warn(name, UNKNOWN_PRAGMA, "unknown pragma `%s`", name.text);
			if (try known = closest(name.text, PRAGMAS))
			{
				help("did you mean `%s`?", known);
			}
			else
			{
				help("the pragmas are `%s`", string::tjoin(PRAGMAS, "`, `"));
			}
	}
}

fn void Parser.inline_conflict(&self, Token* name, String message) @noreturn
{
	report(name, PRAGMA_CONFLICT, "%s", message);
	help("keep only one of the two before the function");
	abort_compilation();
}

fn void Parser.bad_symbol(&self, Token* symbol, String message) @noreturn
{
	report(symbol, EXPORT_SYMBOL, "%s", message);
	help("a symbol is made of letters, digits, `_`, `.` and `$`");
	abort_compilation();
}

fn void Parser.expansion_limit_reached(&self, Token* word, String what) @noreturn
{
	report(word, EXPANSION_LIMIT, "the %s exceeded the expansion limit (it expanded %d times)", what, word.depth);
	help("%s %s that uses itself never ends; if the depth is wanted, raise the limit with `#pragma expansion_limit` or `-E`", article(what), what);
	abort_compilation();
}

fn void Parser.set_entry(&self, String name)
{
	self.program.entry = name;
	self.predefine("ENTRY", string_token(name));
}

fn Pending Parser.take_pending(&self)
{
	Pending pending = self.pending;
	self.pending = {};
	return pending;
}

<*
 Warns about the pragmas that the declaration cannot use.
*>
fn void Parser.reject_pragmas(&self, Pending* pending, Token* keyword, bool export, bool attributes, bool pack = false)
{
	bool unused = (pending.export_name.len && !export) || ((pending.internal || pending.inline_mode != AUTOMATIC || pending.caller_place) && !attributes)
		|| (pending.pack && !pack) || (pending.noreturn && !attributes && !export);
	if (!unused) return;
	warn(pending.token, UNUSED_PRAGMAS, "some pragmas before `%s` do not apply to it and are ignored", keyword.text);
	help("`export`, `inline`, `noinline`, `internal`, `caller_place` and `noreturn` apply to functions, `pack` to structs and unions");
}

fn void Parser.discard_pragmas(&self)
{
	if (!self.pending.active()) return;
	warn(self.pending.token, IGNORED_PRAGMAS, "the pragmas before this are ignored: they apply to `fn`, `extern`, `define`, `const` and `struct` declarations");
	help("put the pragmas right before the declaration they apply to");
	self.pending = {};
}

fn void Parser.deprecation(&self, Token* token, Symbol* symbol)
{
	if (symbol.deprecated.len) warn(token, DEPRECATED, "`%s` is deprecated: %s", token.text, symbol.deprecated);
}

fn Token* string_token(String text) => mem::tnew(Token, { .kind = STR, .text = text, .str = text, .loc = { "<predefined>", 0, 0, 0 } });
fn Token* number_token(long number) => mem::tnew(Token, { .kind = INT, .text = string::tformat("%d", number), .number = number, .loc = { "<predefined>", 0, 0, 0 } });
fn Token* bool_token(bool value) => mem::tnew(Token, { .kind = KEYWORD, .keyword = value ? TRUE : FALSE, .text = value ? "true" : "false", .loc = { "<predefined>", 0, 0, 0 } });

fn void Parser.predefine(&self, String name, Token* value)
{
	Symbol symbol = { .kind = MACRO, .name = name, .predefined = true };
	symbol.body.push(value);
	self.symbols.set(name, symbol);
}

fn void Parser.predefine_all(&self)
{
	Target* target = self.target;
	Options* options = self.options;
	self.predefine("ARCH", string_token(target.arch_name));
	self.predefine("OS", string_token(target.os));
	self.predefine("TARGET", string_token(target.name));
	self.predefine("BITS", number_token(target.bits));
	self.predefine("LIBRARY", bool_token(options.library));
	self.predefine("SHARED", bool_token(options.shared));
	self.predefine("LIBC", bool_token(!target.linux));
	self.predefine("ENTRY", string_token(options.entry));
	self.predefine("OPTIMIZE", string_token(options.optimize.len > 1 ? options.optimize[1..] : "O0"));
	self.predefine("DEBUG", bool_token(options.debug));
	self.predefine("CROSS", bool_token(target.name != host_target_name()));
	self.predefine("VERSION_MAJOR", number_token(VERSION_MAJOR));
	self.predefine("VERSION_MINOR", number_token(VERSION_MINOR));
	self.predefine("VERSION_PATCH", number_token(VERSION_PATCH));
}
