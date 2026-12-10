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
}

fn bool Pending.active(&self) => self.deprecated.len || self.export_name.len || self.internal || self.inline_mode != AUTOMATIC || self.pack;

struct Stream
{
	List{Token*} tokens;
	Lexer*       lexer;
}

fn String canonical_path(String file)
{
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
	sources.set(file, source);
	stream.lexer = new_lexer(file, source, canonical, from);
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
			if (token) return self.track(token);
			self.finish_file(stream.lexer);
		}
		else if (try token = stream.tokens.pop())
		{
			return token;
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
	fail(opener, "unclosed `%s`", opener.text);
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
	if (line.len() == 0) fail(directive, "`%s` expects a name", directive.text);
	if (line[0].kind != WORD) fail(line[0], "`%s` expects a name but found %s", directive.text, line[0].kind.label);
	if (line.len() > 1) fail(line[1], "unexpected token after the name in `%s`", directive.text);
	return line[0];
}

fn void Parser.no_more(&self, Lexer* lexer, Token* directive)
{
	Token* extra = lexer.next(true);
	if (extra) fail(extra, "unexpected token after `%s`", directive.text);
}

<*
 Evaluates the rest of the line as a compile time expression. The line is closed with a
 synthetic `end`, so that the evaluator used by `const` and `static_assert` can be reused.
*>
fn bool Parser.condition(&self, Lexer* lexer, Token* directive)
{
	List{Token*} line = self.line_tokens(lexer);
	if (line.len() == 0) fail(directive, "`%s` expects an expression", directive.text);
	line.push(directive.like(KEYWORD, "end", END));
	Stream* buffer = self.push_buffer(line.array_view());
	Cell value = self.eval(directive);
	while (self.streams.len() > 0 && self.streams[self.streams.len() - 1] != buffer)
	{
		Stream* top = self.streams[self.streams.len() - 1];
		if (top.tokens.len() > 0) fail(top.tokens[top.tokens.len() - 1], "unexpected token in the condition of `%s`", directive.text);
		self.streams.pop()!!;
	}
	if (buffer.tokens.len() > 0) fail(buffer.tokens[buffer.tokens.len() - 1], "unexpected token in the condition of `%s`", directive.text);
	self.streams.pop()!!;
	if (value.type != BOOL) fail(directive, "the condition of `%s` must be a bool but it is of type `%s`", directive.text, value.type.label());
	return value.value != 0;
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
	if (lexer.conditionals.len() == 0) fail(directive, "`%s` without a matching `#if`", directive.text);
	return &lexer.conditionals[lexer.conditionals.len() - 1];
}

fn void Parser.check_order(&self, Conditional* frame, Token* directive)
{
	if (directive.text == "#else")
	{
		if (frame.else_seen) fail(directive, "`#else` after `#else`");
		frame.else_seen = true;
	}
	else if (frame.else_seen)
	{
		fail(directive, "`%s` after `#else`", directive.text);
	}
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
			fail(token, "%s", self.message(lexer, token));
		case "#warning":
			warn(token, "%s", self.message(lexer, token));
		default:
			self.pragma(lexer, token);
	}
}

fn String Parser.message(&self, Lexer* lexer, Token* directive)
{
	List{Token*} line = self.line_tokens(lexer);
	if (line.len() != 1 || line[0].kind != STR) fail(directive, "`%s` expects a string", directive.text);
	return line[0].str;
}

fn Token* Parser.argument(&self, Token* name, List{Token*}* arguments, TokenKind kind, String what)
{
	if (arguments.len() != 1 || (*arguments)[0].kind != kind) fail(name, "`#pragma %s` expects %s", name.text, what);
	return (*arguments)[0];
}

fn void Parser.no_arguments(&self, Token* name, List{Token*}* arguments)
{
	if (arguments.len() > 0) fail((*arguments)[0], "`#pragma %s` takes no arguments", name.text);
}

fn void Parser.pragma(&self, Lexer* lexer, Token* directive)
{
	List{Token*} arguments = self.line_tokens(lexer);
	if (arguments.len() == 0) fail(directive, "`#pragma` expects a name");
	Token* name = arguments[0];
	arguments.remove_at(0);
	if (name.kind != WORD) fail(name, "`#pragma` expects a name but found %s", name.kind.label);
	if (!self.pending.token) self.pending.token = name;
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
			if (self.pending.inline_mode == NEVER) fail(name, "`#pragma inline` conflicts with `#pragma noinline`");
			self.pending.inline_mode = ALWAYS;
		case "noinline":
			self.no_arguments(name, &arguments);
			if (self.pending.inline_mode == ALWAYS) fail(name, "`#pragma noinline` conflicts with `#pragma inline`");
			self.pending.inline_mode = NEVER;
		case "export":
			Token* symbol = self.argument(name, &arguments, STR, "a symbol name");
			if (!symbol.str.len) fail(symbol, "the symbol name cannot be empty");
			foreach (c : symbol.str) if (!c.is_alnum() && c != '_' && c != '.' && c != '$') fail(symbol, "invalid symbol name `%s`", symbol.str);
			self.pending.export_name = symbol.str;
		case "internal":
			self.no_arguments(name, &arguments);
			self.pending.internal = true;
		case "pack":
			long alignment = 1;
			if (arguments.len() > 0) alignment = self.argument(name, &arguments, INT, "an alignment").number;
			if (alignment < 1 || alignment > 16 || (alignment & (alignment - 1)) != 0) fail(name, "the alignment of `#pragma pack` must be 1, 2, 4, 8 or 16");
			self.pending.pack = (int)alignment;
		case "expansion_limit":
			Token* limit = self.argument(name, &arguments, INT, "a number");
			if (limit.number < 1 || limit.number > 2147483647) fail(limit, "the expansion limit must be a positive number");
			if (lexer.saved_limit < 0) lexer.saved_limit = self.expansion_limit;
			self.expansion_limit = (int)limit.number;
		case "entry":
			Token* entry = self.argument(name, &arguments, WORD, "a function name");
			if (!self.options.entry_set) self.set_entry(entry.text);
		default:
			if (self.pending.token == name) self.pending.token = null;
			warn(name, "unknown pragma `%s`", name.text);
	}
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
	bool unused = (pending.export_name.len && !export) || ((pending.internal || pending.inline_mode != AUTOMATIC) && !attributes) || (pending.pack && !pack);
	if (unused) warn(pending.token, "some pragmas before `%s` do not apply to it and are ignored", keyword.text);
}

fn void Parser.discard_pragmas(&self)
{
	if (!self.pending.active()) return;
	warn(self.pending.token, "the pragmas before this are ignored: they apply to `fn`, `extern`, `define`, `const` and `struct` declarations");
	self.pending = {};
}

fn void Parser.deprecation(&self, Token* token, Symbol* symbol)
{
	if (symbol.deprecated.len) warn(token, "`%s` is deprecated: %s", token.text, symbol.deprecated);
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
