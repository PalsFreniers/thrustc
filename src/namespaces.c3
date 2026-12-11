module thrust;
import std::collections;

<*
 A namespace open around declarations: `io`, then `io::file` inside it.
*>
struct Space
{
	String name;    // In full: `io::file`.
	Token* opener;
}

<*
 `use io` or `use io as i`, until the `end` of the namespace where it is written or the end of its file.
*>
struct Use
{
	String space;   // In full.
	String short_name;  // Empty for `use io`, which opens the names of `io`.
	sz     level;   // The number of namespaces open where it is written.
}

<*
 The namespaces and the `use` of a place in the program: a file starts outside of any, and the
 instances of a generic see those of its declaration.
*>
struct Names
{
	Space[] spaces;
	Use[]   uses;
	bool    privacy;
}

fn Names Parser.save_names(&self)
{
	Names names = { mem::talloc_array(Space, self.spaces.len()), mem::talloc_array(Use, self.uses.len()), self.privacy };
	names.spaces[..] = self.spaces.array_view()[..];
	names.uses[..] = self.uses.array_view()[..];
	return names;
}

fn void Parser.restore_names(&self, Names names)
{
	self.spaces.clear();
	self.uses.clear();
	foreach (space : names.spaces) self.spaces.push(space);
	foreach (use : names.uses) self.uses.push(use);
	self.privacy = names.privacy;
}

<*
 An instance is read with the namespaces and the `use` of its generic, until `leave_generic`.
*>
fn void Parser.enter_generic(&self, Generic* generic)
{
	self.outer.push(self.save_names());
	self.restore_names(generic.names);
	self.privacy = false;
}

fn void Parser.leave_generic(&self) => self.restore_names(self.outer.pop()!!);

<*
 The full name of `name` declared here: `io::print` in the namespace `io`.
*>
fn String Parser.qualified(&self, String name) => self.spaces.len() ? string::tformat("%s::%s", self.here_space(), name) : name;

fn String Parser.here_space(&self) => self.spaces.len() ? self.spaces[self.spaces.len() - 1].name : "";

<*
 Declares `symbol` under its full name, in the current namespace.
*>
fn Symbol* Parser.declare(&self, String full, Symbol symbol)
{
	symbol.name = full;
	symbol.space = self.here_space();
	symbol.is_private = self.privacy;
	self.symbols.set(full, symbol);
	return self.symbols.get_ref(full)!!;
}

<*
 What `name` names here: from the innermost namespace open to the global names, then in the namespaces
 opened with `use`. `i::print` is `io::print` after `use io as i`.
 With `types`, only the types count: where a type is written, `str` is the type even in a namespace that has a
 function `str`.
*>
fn Symbol*? Parser.find(&self, String name, bool types = false)
{
	// A type parameter bound for an instance comes before the names of the namespaces.
	if (try bound = self.symbols.get_ref(name)) if (bound.parameter) return bound;
	if (try colons = name.index_of("::"))
	{
		String head = name[:colons];
		foreach_r (use : self.uses)
		{
			if (use.short_name != head) continue;
			name = string::tformat("%s%s", use.space, name[colons..]);
			break;
		}
	}
	foreach_r (space : self.spaces)
	{
		if (try symbol = self.symbols.get_ref(string::tformat("%s::%s", space.name, name))) if (!types || symbol.is_type()) return self.visible(symbol);
	}
	if (try symbol = self.symbols.get_ref(name)) if (!types || symbol.is_type()) return self.visible(symbol);
	Symbol* found;
	foreach (use : self.uses)
	{
		if (use.short_name.len) continue;
		Symbol*? symbol = self.symbols.get_ref(string::tformat("%s::%s", use.space, name));
		if (catch symbol) continue;
		if (types && !symbol.is_type()) continue;
		if (symbol.is_private && !self.inside(symbol.space)) continue;
		if (found && found != symbol) self.ambiguous(name, found, symbol);
		found = symbol;
	}
	if (!found) return NOT_FOUND~;
	return found;
}

fn bool Parser.inside(&self, String space)
{
	String here = self.here_space();
	return here == space || (here.starts_with(space) && here[space.len..].starts_with("::"));
}

fn Symbol* Parser.visible(&self, Symbol* symbol)
{
	if (!symbol.is_private || self.inside(symbol.space)) return symbol;
	report(self.last, PRIVATE_NAME, "`%s` is private to the namespace `%s`", symbol.name, symbol.space);
	if (symbol.token) note(symbol.token.loc, "`%s` is declared here", symbol.name);
	help("only the declarations of `%s` can use it; remove `private` to share it", symbol.space);
	abort_compilation();
}

fn void Parser.ambiguous(&self, String name, Symbol* first, Symbol* second) @noreturn
{
	report(self.last, AMBIGUOUS_NAME, "`%s` is both `%s` and `%s`, from namespaces opened with `use`", name, first.name, second.name);
	if (first.token) note(first.token.loc, "`%s` is declared here", first.name);
	if (second.token) note(second.token.loc, "`%s` is declared here", second.name);
	help("write its full name, `%s` or `%s`", first.name, second.name);
	abort_compilation();
}

<*
 `namespace io`: the declarations up to the matching `end` are named `io::<name>`. A namespace can be
 opened again, also in other files.
*>
fn void Parser.open_namespace(&self, Token* keyword)
{
	self.top_level(keyword);
	Token* name = self.expect(keyword, WORD, "namespace name");
	String full = self.qualified(name.text);
	Symbol*? existing = self.symbols.get_ref(full);
	if (catch existing)
	{
		self.check_new(name);
		bool privacy = self.privacy;
		self.privacy = false;
		self.declare(full, { .kind = NAMESPACE, .token = name, .text = string::tformat("namespace %s", full) });
		self.privacy = privacy;
	}
	else if (existing.kind != NAMESPACE)
	{
		self.check_new(name);
	}
	self.refer(name, self.symbols.get_ref(full)!!);
	self.spaces.push({ full, keyword });
}

<*
 The `end` of a namespace, when no block is open outside of a function.
*>
fn bool Parser.close_namespace(&self)
{
	if (self.current || !self.spaces.len()) return false;
	self.spaces.pop()!!;
	while (self.uses.len() && self.uses[self.uses.len() - 1].level > self.spaces.len()) self.uses.pop()!!;
	return true;
}

<*
 A file starts outside of any namespace, without the `use` of the file that includes it.
*>
fn void Parser.enter_file(&self, Stream* stream)
{
	stream.names = self.save_names();
	self.spaces.clear();
	self.uses.clear();
}

fn void Parser.leave_file(&self, Stream* stream)
{
	if (!self.spaces.len()) return self.restore_names(stream.names);
	Token* opener = self.spaces[self.spaces.len() - 1].opener;
	self.restore_names(stream.names);
	report(opener, UNCLOSED_BLOCK, "the `namespace` block is never closed");
	help("close it with `end` in the same file, after its last declaration");
	abort_compilation();
}

<*
 `use io` opens the names of `io`, `use io as i` names it `i`.
*>
fn void Parser.use_namespace(&self, Token* keyword)
{
	self.top_level(keyword);
	Token* name = self.expect(keyword, WORD, "namespace name");
	Symbol*? space = self.lookup(name.text);
	if (catch space) self.not_a_namespace(name, null);
	if (space.kind != NAMESPACE) self.not_a_namespace(name, space);
	self.refer(name, space);
	String short_name;
	Token*? next = self.next();
	if (try next)
	{
		if (next.kind == KEYWORD && next.keyword == AS)
		{
			Token* given = self.expect(next, WORD, "namespace alias");
			if (!is_identifier(given.text)) fail(given, QUALIFIED_NAME, "the alias `%s` must be a name without `::`", given.text);
			short_name = given.text;
		}
		else
		{
			self.unread(next);
		}
	}
	self.uses.push({ space.name, short_name, self.spaces.len() });
}

fn void Parser.not_a_namespace(&self, Token* name, Symbol* symbol) @noreturn
{
	if (symbol)
	{
		report(name, UNKNOWN_NAMESPACE, "`%s` is %s %s, not a namespace", name.text, article(symbol.kind.label), symbol.kind.label);
		if (symbol.token) note(symbol.token.loc, "`%s` is defined here", name.text);
	}
	else
	{
		report(name, UNKNOWN_NAMESPACE, "unknown namespace `%s`", name.text);
		List{String} names;
		names.tinit();
		foreach (key : self.symbols.tkeys()) if (self.symbols.get_ref(key)!!.kind == NAMESPACE) names.push(key);
		suggest(name.text, names.array_view());
	}
	help("`use` names a namespace declared before it with `namespace <name> ... end`");
	abort_compilation();
}

<*
 `private` before a declaration of a namespace: only the declarations of the namespace can use it.
*>
fn void Parser.private_declaration(&self, Token* keyword)
{
	self.top_level(keyword);
	if (!self.spaces.len()) self.misplaced(keyword, "`private` is only allowed in a namespace", "a private declaration is seen only in its namespace: `namespace io private fn helper ... end end`");
	Token*? next = self.next();
	if (catch next) self.misplaced(keyword, "`private` must be followed by a declaration", "write it right before `fn`, `struct`, `const` or another declaration");
	bool declaration = next.kind == KEYWORD && (next.keyword == MEMORY || (only_top_level(next.keyword) && next.keyword != OPERATOR && next.keyword != NAMESPACE && next.keyword != USE && next.keyword != PRIVATE));
	if (!declaration) self.misplaced(keyword, "`private` must be followed by a declaration", "write it right before `fn`, `struct`, `const` or another declaration");
	self.privacy = true;
	self.parse(next);
	self.privacy = false;
}

fn bool Symbol.is_type(&self) => self.kind == TYPE || self.kind == GENERIC_TYPE;
