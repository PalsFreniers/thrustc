module thrust;
import std::collections;

<*
 `fn name[T,U] <signature> as <body> end`: the words of the function are kept, and each use with types,
 `name[int,ptr(int)]`, compiles them again with the parameters bound to the types. Only the parameters
 and the blocks are checked at the declaration, the rest at each instantiation.
*>
struct Generic
{
	Token*       keyword;
	Token*       name;
	List{Token*} parameters;
	List{Token*} words;       // From the signature to the end of the body, without the last `end`.
	sz           body;        // The index of the word after `as`.
	Token*       end;
	Pending      pending;
	int          limit;       // The expansion limit of its file, for the instances compiled after it.
	Names        names;       // The namespaces and the `use` of its declaration, for its instances.
	String       full;        // Its name with its namespaces, `io::max`, or `List:push` for a method.
	List{Bound}  bounds;      // The models that its type parameters want, `[T is Ordered]`.
	List{DataType} values;    // For each parameter, the type of its value, `uint` for `[uint N]`, or NO_TYPE for a type.
}

struct Bound
{
	sz      parameter;
	Symbol* model;
	Token*  token;
}

struct Instance
{
	Function*   function;
	List{Param} params;
	Generic*    generic;
	Symbol*[]   arguments;
	Token*      origin;
}

<*
 `fn name[T]`, `struct Name[T]` or `union Name[T]`: the parameters and the words up to the matching `end`.
 For `fn List[T]:push`, `name` is `List[T]`, `owner` the generic struct and `method` the name of the method.
*>
fn void Parser.generic_declaration(&self, Token* keyword, Token* name, Pending* pending, String method = "", Symbol* owner = null)
{
	sz open = name.text.index_of_char('[')!!;
	Token* base = self.renamed(name, name.text[:open]);
	base.loc.len = (int)open;
	if (!method.len) self.check_new(base);
	Generic* generic = mem::tnew(Generic, { .keyword = keyword, .name = base, .pending = *pending, .limit = self.expansion_limit });
	List{Token*} pieces = self.parameter_pieces(name, open);
	if (pieces.len() == 1) bad_type_parameters(name, "the type parameters must be names between `[` and `]`, separated by commas");
	sz at;
	while (true)
	{
		if (at == pieces.len() || pieces[at].text == "," || pieces[at].text == "]")
		{
			// Point at the comma or the bracket where the name is missing.
			Token* token = self.renamed(at == pieces.len() ? pieces[^1] : pieces[at], "");
			token.loc.col--;
			token.loc.len = 2;
			bad_type_parameters(token, "a type parameter is missing in the list");
		}
		Token* token = pieces[at++];
		DataType value_type = NO_TYPE;
		if (at < pieces.len() && names_piece(pieces[at]))
		{
			// `uint N`: a constant parameter, the type of its value then its name.
			value_type = self.constant_parameter_type(token);
			token = pieces[at++];
		}
		String parameter = token.text;
		if (!is_identifier(parameter)) bad_type_parameters(token, string::tformat("`%s` is not a valid type parameter name", parameter));
		foreach (other : generic.parameters)
		{
			if (other.text != parameter) continue;
			report(token, DUPLICATE_TYPE_PARAMETER, "the type parameter `%s` is declared twice", parameter);
			note(other.loc, "first declared here");
			help("give each type parameter its own name");
			abort_compilation();
		}
		Symbol* hidden = self.conflict(parameter, false, false);
		if (hidden || @ok(find_intrinsic(parameter)) || @ok(find_keyword(parameter)))
		{
			report(token, TYPE_PARAMETER_CONFLICT, "the type parameter `%s` would hide %s", parameter, hidden ? string::tformat("the %s `%s`", hidden.kind.label, parameter) : "a word of the language");
			if (hidden && hidden.token) note(hidden.token.loc, "`%s` is defined here", parameter);
			help("choose another name for the type parameter");
			abort_compilation();
		}
		generic.parameters.push(token);
		generic.values.push(value_type);
		if (at < pieces.len() && pieces[at].text == "is")
		{
			if (value_type != NO_TYPE) bad_type_parameters(pieces[at], string::tformat("the constant parameter `%s` takes a value, which satisfies no model", parameter));
			if (method.len) bad_type_parameters(pieces[at], "the methods of a generic type take the models of its type parameters from its declaration");
			while (true)
			{
				at++;
				if (at == pieces.len() || pieces[at].text == "," || pieces[at].text == "]") bad_type_parameters(pieces[at - 1], string::tformat("expected a model after `%s`", pieces[at - 1].text));
				Token* model = pieces[at++];
				generic.bounds.push({ generic.parameters.len() - 1, self.model_named(model), model });
				if (at == pieces.len() || pieces[at].text != "and") break;
			}
		}
		if (pieces[at].text == "]") break;
		if (pieces[at].text != ",") bad_type_parameters(pieces[at], string::tformat("expected `,` or `]` after `%s` but found `%s`", pieces[at - 1].text, pieces[at].text));
		at++;
	}
	int depth;
	bool found;
	while (true)
	{
		Token*? popped = self.next();
		if (catch popped) unclosed_definition(base, string::tformat("expected `end` at the end of the %s", what_generic(keyword)));
		Token* token = popped;
		if (token.kind == KEYWORD)
		{
			if (token.keyword == END)
			{
				if (depth == 0)
				{
					generic.end = token;
					break;
				}
				depth--;
			}
			else if (opens_block(token.keyword))
			{
				depth++;
			}
			else if (token.keyword == AS && depth == 0 && !found)
			{
				found = true;
				generic.body = generic.words.len() + 1;
			}
		}
		generic.words.push(token);
	}
	DString header;
	header.tinit();
	header.appendf(method.len ? "%s %s:%s" : "%s %s", keyword.text, name.text, method);
	if (keyword.keyword == FUNCTION)
	{
		if (!found) fail(base, SIGNATURE_SYNTAX, "the generic function `%s` has no `as` between its signature and its body", base.text);
		foreach (word : generic.words.array_view()[:generic.body - 1]) header.appendf(" %s", word.text);
	}
	else
	{
		// The members of a struct or a union are all its words.
		generic.body = 0;
	}
	SymbolKind kind = keyword.keyword == FUNCTION ? GENERIC : GENERIC_TYPE;
	String key = self.qualified(base.text);
	if (method.len)
	{
		key = string::tformat("%s:%s", owner.name, method);
		self.new_method(base, key);
		sz count = self.generics.get(owner.name)!!.parameters.len();
		if (generic.parameters.len() != count)
		{
			report(name, TYPE_ARGUMENT_COUNT, "the methods of `%s` take its %d type parameter%s but %d %s given", owner.name, count, count == 1 ? "" : "s", generic.parameters.len(), generic.parameters.len() == 1 ? "is" : "are");
			note(owner.token.loc, "`%s` is declared here", owner.name);
			help("name the type parameters of the struct, in order: they are bound to the types of the instance");
			abort_compilation();
		}
	}
	Symbol* symbol = self.declare(key, { .kind = kind, .token = base, .text = header.str_view(), .deprecated = pending.deprecated });
	generic.names = self.save_names();
	generic.full = symbol.name;
	self.generics.set(symbol.name, generic);
}

<*
 The words between the brackets of `name`, which opens them at `open`, each a token at its place: the names, `is`,
 `and`, the commas and the last `]`. The list goes on in the next words when it has spaces, `[T is Ordered]`.
*>
fn List{Token*} Parser.parameter_pieces(&self, Token* name, sz open)
{
	List{Token*} pieces;
	pieces.tinit();
	Token* word = name;
	sz from = open + 1;
	while (true)
	{
		String text = word.text;
		sz start = from;
		for (sz i = from; i <= text.len; i++)
		{
			bool closes = i < text.len && text[i] == ']';
			if (i < text.len && text[i] != ',' && !closes) continue;
			if (i > start) pieces.push(self.piece(word, start, text[start:i - start]));
			if (i == text.len) break;
			pieces.push(self.piece(word, i, text[i:1]));
			start = i + 1;
			if (!closes) continue;
			if (i + 1 != text.len) bad_type_parameters(name, "the type parameters must be names between `[` and `]`, separated by commas");
			return pieces;
		}
		Token*? next = self.next();
		if (catch next) bad_type_parameters(name, "the type parameters must be names between `[` and `]`, separated by commas");
		if (next.kind != WORD) bad_type_parameters(next, string::tformat("expected a type parameter or `]` but found `%s`", next.text));
		word = next;
		from = 0;
	}
}

fn bool names_piece(Token* piece) => piece.text != "," && piece.text != "]" && piece.text != "is" && piece.text != "and";

<*
 The type of the value of a constant parameter, which `token` names: an integer, `bool` or an enum.
*>
fn DataType Parser.constant_parameter_type(&self, Token* token)
{
	Symbol*? symbol = self.lookup_type(token.text);
	if (catch symbol) self.unknown_type(token, token.text, " of the constant parameter");
	if (symbol.kind != TYPE) not_a_type(token, token.text, symbol);
	self.refer(token, symbol);
	DataType type = symbol.type;
	if (type.base().is_int() || type == BOOL || type.is_enum()) return type;
	report(token, CONSTANT_PARAMETER_TYPE, "a constant parameter cannot be %s `%s`", article(type.label()), type.label());
	help("its value is known while compiling and names its instance: give it an integer type, `bool` or an enum, such as `[uint N]`");
	abort_compilation();
}

<*
 `token` with the next words when it opens a `[` that it does not close, `Buffer[int, SIZE 2 *]`: the words of the
 brackets, separated by spaces.
*>
fn Token* Parser.joined(&self, Token* token)
{
	if (token.kind != WORD || !token.text.contains("[")) return token;
	int depth;
	foreach (c : token.text)
	{
		if (c == '[') depth++;
		if (c == ']') depth--;
	}
	if (depth <= 0) return token;
	DString text;
	text.tinit();
	text.append(token.text);
	while (depth > 0)
	{
		Token*? next = self.next();
		if (catch next) bad_type_arguments(token, string::tformat("`%s` opens a `[` that is never closed", token.text));
		text.appendf(" %s", next.text);
		foreach (c : next.text)
		{
			if (c == '[') depth++;
			if (c == ']') depth--;
		}
	}
	Token* whole = self.renamed(token, text.str_view());
	whole.loc.len = (int)whole.text.len;
	return whole;
}

<*
 The value of the constant parameter `parameter` of type `type`, from the expression `text` between the brackets of
 `token`: a constant that the instance binds to the name of the parameter.
*>
fn Symbol* Parser.constant_argument(&self, Token* token, String text, DataType type, Token* parameter)
{
	Lexer* lexer = new_lexer(token.loc.file, text);
	List{Token*} words;
	words.tinit();
	while (true)
	{
		Token* word = lexer.next();
		if (!word) break;
		word.loc = token.loc;
		words.push(word);
	}
	Token* end = mem::tnew(Token, { .kind = KEYWORD, .keyword = END, .text = "end", .loc = token.loc });
	words.push(end);
	if (words.len() == 2 && words[0].kind == WORD)
	{
		Symbol*? named = self.lookup_type(words[0].text);
		if (try named) if (named.kind == TYPE || named.kind == GENERIC_TYPE)
		{
			report(token, CONSTANT_ARGUMENT, "`%s` is a type, but the parameter `%s` takes a value of `%s`", words[0].text, parameter.text, type.label());
			note(parameter.loc, "the parameter is declared here");
			help("give a value known while compiling: a literal, a constant, an enumerator or an expression such as `SIZE 2 *`");
			abort_compilation();
		}
	}
	self.push_buffer(words.array_view());
	Cell value = self.eval(token);
	bool fits = type == BOOL ? value.type == BOOL : type.is_enum() ? value.type == type : value.type.base().is_int() && !value.type.is_enum() && normalize(type, value.value, self.bits) == value.value && (type.is_signed() || value.value >= 0 || value.type.is_unsigned_wide(self.bits));
	if (!fits)
	{
		report(token, CONSTANT_ARGUMENT, "the parameter `%s` takes a value of `%s`, but `%s` is %s `%s` of value %s", parameter.text, type.label(), text.trim(), article(value.type.label()), value.type.label(), value.text());
		note(parameter.loc, "the parameter is declared here");
		help("give a value of `%s` known while compiling, in its range", type.label());
		abort_compilation();
	}
	long normal = normalize(type, value.value, self.bits);
	return mem::tnew(Symbol, { .kind = CONST, .token = parameter, .name = parameter.text, .type = type, .value = normal, .text = constant_text(type, normal) });
}

<*
 A value of a constant parameter as the name of an instance writes it: `16`, `true`, `Color::RED`.
*>
fn String constant_text(DataType type, long value)
{
	if (type == BOOL) return value ? "true" : "false";
	if (type.is_enum())
	{
		Symbol* symbol = type.info().symbol;
		if (symbol) foreach (field : symbol.fields) if (field.offset == value) return string::tformat("%s::%s", type.label(), field.name);
		return string::tformat("%d", value);
	}
	return type.is_signed() ? string::tformat("%d", value) : string::tformat("%d", (ulong)value);
}

fn Token* Parser.piece(&self, Token* word, sz start, String text)
{
	Token* token = self.renamed(word, text);
	token.loc.col += (int)start;
	token.loc.len = (int)text.len;
	return token;
}

fn String what_generic(Token* keyword) => keyword.keyword == FUNCTION ? "function" : keyword.text;

fn bool is_identifier(String text)
{
	if (!text.len || text[0].is_digit()) return false;
	foreach (c : text) if (!c.is_alnum() && c != '_') return false;
	return true;
}

<*
 A type name, with its namespaces: `Point`, `geo::Point`.
*>
fn bool is_type_path(String text)
{
	foreach (part : text.tsplit("::")) if (!is_identifier(part)) return false;
	return true;
}

fn void bad_type_parameters(Token* token, String message) @noreturn
{
	report(token, TYPE_PARAMETERS_SYNTAX, "%s", message);
	help("write the parameters between brackets, separated by commas: a type is a name, `T`, with the models it wants after `is`, `T is Ordered`, and a constant its type then its name, `uint N`");
	abort_compilation();
}

<*
 The function that a word such as `max[int]` names, instantiated the first time; not found when the word
 is not of this form.
*>
fn Function*? Parser.generic_use(&self, Token* token)
{
	sz? open = token.text.index_of_char('[');
	if (catch open) return NOT_FOUND~;
	if (!open) return NOT_FOUND~;
	String base = token.text[:open];
	Symbol*? symbol = self.lookup(base);
	if (catch symbol) return NOT_FOUND~;
	// A generic struct names a type, which is no word of code.
	if (symbol.kind == GENERIC_TYPE) return NOT_FOUND~;
	if (symbol.kind != GENERIC) not_generic(token, base, symbol, token.text[open..]);
	self.deprecation(token, symbol);
	Generic* generic = self.generics.get(symbol.name)!!;
	Symbol*[] arguments;
	String name = self.instance_name(token, 0, token.text, open, generic, &arguments);
	if (catch self.symbols.get_ref(name)) self.instantiate(token, generic, name, arguments);
	Symbol* instance = self.symbols.get_ref(name)!!;
	// The hover shows the instance, with its types; its definition is the generic function.
	self.refer(token, instance, 0, base.len);
	return instance.function;
}

<*
 The type that `text`, at byte `start` of the word, names when it has the form `Pair[int,ptr(int)]`:
 an instance of a generic struct or union, made the first time; not found when `text` is not of this form.
*>
fn Symbol*? Parser.generic_type(&self, Token* token, sz start, String text)
{
	sz? open = text.index_of_char('[');
	if (catch open) return NOT_FOUND~;
	if (!open) return NOT_FOUND~;
	String base = text[:open];
	Symbol*? symbol = self.lookup_type(base);
	if (catch symbol) return NOT_FOUND~;
	if (symbol.kind == GENERIC) not_a_type(token, base, symbol);
	if (symbol.kind != GENERIC_TYPE) not_generic(token, base, symbol, text[open..]);
	self.deprecation(token, symbol);
	Generic* generic = self.generics.get(symbol.name)!!;
	Symbol*[] arguments;
	String name = self.instance_name(token, start, text, open, generic, &arguments);
	if (catch self.symbols.get_ref(name)) self.instantiate_type(token, generic, name, arguments);
	Symbol* instance = self.symbols.get_ref(name)!!;
	self.refer(token, instance, start, open);
	return instance;
}

fn bool Parser.names_generic_type(&self, String text)
{
	sz? open = text.index_of_char('[');
	if (catch open) return false;
	Symbol*? symbol = self.lookup_type(text[:open]);
	return @ok(symbol) && symbol!!.kind == GENERIC_TYPE;
}

fn void not_generic(Token* token, String base, Symbol* symbol, String types) @noreturn
{
	report(token, NOT_GENERIC, "`%s` is %s %s, it takes no types", base, article(symbol.kind.label), symbol.kind.label);
	if (symbol.token) note(symbol.token.loc, "`%s` is defined here", base);
	help("remove `%s`", types);
	abort_compilation();
}

<*
 The name of the instance that `text` gives, `max[int]` or `Pair[int,ptr(int)]`, whose `[` is at `open`;
 its types go to `arguments`.
*>
fn String Parser.instance_name(&self, Token* token, sz start, String text, sz open, Generic* generic, Symbol*[]* arguments)
{
	String base = text[:open];
	String list = text[open + 1..];
	if (!list.ends_with("]") || list.len == 1) bad_type_arguments(token, "the types must be between `[` and `]`, separated by commas");
	*arguments = self.type_arguments(token, start + open + 1, list[:list.len - 1], generic);
	if (arguments.len != generic.parameters.len())
	{
		report(token, TYPE_ARGUMENT_COUNT, "`%s` takes %d type%s but %d %s given", base, generic.parameters.len(), generic.parameters.len() == 1 ? "" : "s", arguments.len, arguments.len == 1 ? "is" : "are");
		note(generic.name.loc, "`%s` is declared here", base);
		help("give one type for each parameter, in order");
		abort_compilation();
	}
	DString name;
	name.tinit();
	name.appendf("%s[", generic.full);
	foreach (i, argument : *arguments) name.appendf(i ? ",%s" : "%s", argument.kind == CONST ? argument.text : spelled(argument.type));
	name.append_char(']');
	return name.str_view();
}

fn void bad_type_arguments(Token* token, String message) @noreturn
{
	report(token, TYPE_ARGUMENTS_SYNTAX, "%s", message);
	help("write the types without spaces, a pointer as `ptr(T)` and an array as `array(T)`: `max[ptr(int)]`");
	abort_compilation();
}

<*
 The types of a list such as `int,ptr(Point)`, which starts at byte `start` of the word.
*>
fn Symbol*[] Parser.type_arguments(&self, Token* token, sz start, String list, Generic* generic = null)
{
	List{Symbol*} types;
	types.tinit();
	sz first;
	int depth;
	foreach (i, c : list)
	{
		if (c == '(' || c == '[') depth++;
		if (c == ')' || c == ']') depth--;
		if (c != ',' || depth) continue;
		types.push(self.generic_argument(token, start + first, list[first:i - first], generic, types.len()));
		first = i + 1;
	}
	types.push(self.generic_argument(token, start + first, list[first..], generic, types.len()));
	return types.array_view();
}

<*
 The argument `index` of an instance of `generic`: a value for a constant parameter, else a type, the spaces around it
 left out.
*>
fn Symbol* Parser.generic_argument(&self, Token* token, sz start, String text, Generic* generic, sz index)
{
	if (generic && index < generic.values.len() && generic.values[index] != NO_TYPE)
	{
		if (!text.trim().len) bad_type_arguments(token, "a value is missing in the list");
		return self.constant_argument(token, text, generic.values[index], generic.parameters[index]);
	}
	String trimmed = text.trim();
	sz skipped = text.len - text.trim_left().len;
	return self.type_argument(token, start + skipped, trimmed);
}

fn Symbol* Parser.type_argument(&self, Token* token, sz start, String text)
{
	if (!text.len) bad_type_arguments(token, "a type is missing in the list");
	foreach (String constructor : { "ptr", "array" })
	{
		if (!text.starts_with(constructor) || text.len < constructor.len + 2 || text[constructor.len] != '(' || !text.ends_with(")")) continue;
		Symbol* inner = self.type_argument(token, start + constructor.len + 1, text[constructor.len + 1:text.len - constructor.len - 2]);
		return constructor == "ptr" ? self.symbol_of(pointer_to(inner.type)) : self.slice_symbol(inner);
	}
	if (try instance = self.generic_type(token, start, text)) return instance;
	if (!is_type_path(text)) bad_type_arguments(token, string::tformat("`%s` is not a type", text));
	Symbol*? symbol = self.lookup_type(text);
	if (catch symbol) self.unknown_type(token, text, " in the types");
	self.refer(token, symbol, start, text.len);
	if (symbol.kind != TYPE) not_a_type(token, text, symbol);
	return symbol;
}

<*
 A type as it is written between brackets.
*>
fn String spelled(DataType type)
{
	DString text;
	text.tinit();
	int open;
	while (true)
	{
		if (type.is_typed_pointer())
		{
			text.append("ptr(");
			type = type.pointee();
		}
		else if (type.info().slice)
		{
			text.append("array(");
			type = type.info().pointee;
		}
		else
		{
			break;
		}
		open++;
	}
	text.append(type.label());
	for (int i = 0; i < open; i++) text.append_char(')');
	return text.str_view();
}

<*
 The signature is read now, for the calls; the body after the file, see `next_instance`.
*>
fn void Parser.instantiate(&self, Token* use, Generic* generic, String name, Symbol*[] arguments)
{
	Token* origin = instance_origin(use, generic);
	Function* function = mem::tnew(Function, {
		.token = generic.name.expanded_from(origin), .name = name,
		.internal = generic.pending.internal, .inline_mode = generic.pending.inline_mode,
		.caller_place = generic.pending.caller_place, .noreturn = generic.pending.noreturn,
	});
	Instance instance = { .function = function, .generic = generic, .arguments = arguments, .origin = origin };
	DString header;
	header.tinit();
	header.appendf("fn %s", name);
	// Inside the body of another instance: only the bindings made here are undone.
	sz mark = self.bind(generic, arguments);
	self.enter_generic(generic);
	self.push_buffer(expanded(generic.words.array_view()[:generic.body], origin));
	function.signature = self.signature(AS, &instance.params, function.token, &header);
	self.leave_generic();
	self.unbind(mark);
	self.symbols.set(name, { .kind = FUNCTION, .token = generic.name, .name = name, .function = function, .text = header.str_view(), .deprecated = generic.pending.deprecated });
	check_caller_place(function, &instance.params);
	self.instances.push(instance);
	self.bound_claims(use, generic, arguments);
}

<*
 The models that the type parameters of `generic` want, checked for the types `arguments` of its instance at `use`
 once the program is read, as the `is` of the types.
*>
fn void Parser.bound_claims(&self, Token* use, Generic* generic, Symbol*[] arguments)
{
	foreach (&bound : generic.bounds)
	{
		self.claims.push({ .known = arguments[bound.parameter].type, .model = bound.model, .token = use, .bound = bound.token, .parameter = generic.parameters[bound.parameter].text, .generic = generic });
	}
}

fn Token* instance_origin(Token* use, Generic* generic)
{
	if (use.depth >= generic.limit)
	{
		String what = what_generic(generic.keyword);
		report(use, INSTANTIATION_LIMIT, "the generic %s `%s` exceeded the instantiation limit (it is nested %d times)", what, generic.name.text, use.depth);
		help("a generic %s that instantiates itself with new types never ends; if the depth is wanted, raise the limit with `#pragma expansion_limit` or `-E`", what);
		abort_compilation();
	}
	Token* origin = mem::tnew(Token, *use);
	origin.instance = true;
	return origin;
}

<*
 A struct or a union is made at its first use: its size is needed right away.
*>
fn void Parser.instantiate_type(&self, Token* use, Generic* generic, String name, Symbol*[] arguments)
{
	Token* origin = instance_origin(use, generic);
	sz mark = self.bind(generic, arguments);
	self.enter_generic(generic);
	self.push_buffer(with_end(generic, generic.words.array_view(), origin));
	if (generic.keyword.keyword == STRUCT)
	{
		self.struct_members(generic.name, name, &generic.pending);
	}
	else
	{
		self.union_members(generic.name, name, &generic.pending);
	}
	self.leave_generic();
	self.unbind(mark);
	Symbol* instance = self.symbols.get_ref(name)!!;
	instance.origin = generic;
	instance.arguments = arguments;
	self.bound_claims(use, generic, arguments);
}

<*
 Copies of `words` and of the last `end` of `generic`, from its instance at `origin`.
*>
fn Token*[] with_end(Generic* generic, Token*[] words, Token* origin)
{
	Token*[] copies = mem::talloc_array(Token*, words.len + 1);
	foreach (i, word : words) copies[i] = word.expanded_from(origin);
	copies[words.len] = generic.end.expanded_from(origin);
	return copies;
}

fn Token*[] expanded(Token*[] words, Token* origin)
{
	Token*[] copies = mem::talloc_array(Token*, words.len);
	foreach (i, word : words) copies[i] = word.expanded_from(origin);
	return copies;
}

<*
 The symbol of a name. A type parameter gives the type that it is bound to: its own symbol changes with
 each instance, so the compiler must not keep it.
*>
fn Symbol*? Parser.lookup(&self, String name)
{
	Symbol* symbol = self.find(name)!;
	return symbol.parameter && symbol.kind != CONST ? self.symbol_of(symbol.type) : symbol;
}

<*
 A name where a type is written: the nearest type, else the nearest name, for the error that says what it is.
*>
fn Symbol*? Parser.lookup_type(&self, String name)
{
	if (try symbol = self.find(name, true)) return symbol.parameter && symbol.kind != CONST ? self.symbol_of(symbol.type) : symbol;
	return self.lookup(name);
}

<*
 The type parameters of `generic` name the types `arguments`, until `unbind` with the returned mark.
*>
fn sz Parser.bind(&self, Generic* generic, Symbol*[] arguments)
{
	sz mark = self.bound.len();
	foreach (i, parameter : generic.parameters)
	{
		Shadow shadow = { .name = parameter.text };
		if (try previous = self.symbols.get_ref(parameter.text))
		{
			shadow.previous = *previous;
			shadow.existed = true;
		}
		self.bound.push(shadow);
		Symbol bound = *arguments[i];
		bound.parameter = true;
		self.symbols.set(parameter.text, bound);
	}
	return mark;
}

fn void Parser.unbind(&self, sz mark = 0)
{
	while (self.bound.len() > mark)
	{
		Shadow shadow = self.bound.pop()!!;
		if (shadow.existed)
		{
			self.symbols.set(shadow.name, shadow.previous);
		}
		else
		{
			self.symbols.remove(shadow.name);
		}
	}
}

<*
 Starts the body of the next instance, after the file: all the names of the program are known then.
 Returns false when there is none left.
*>
fn bool Parser.next_instance(&self)
{
	self.unbind();
	if (self.instanced == self.instances.len()) return false;
	Instance* instance = &self.instances[self.instanced++];
	Generic* generic = instance.generic;
	self.bind(generic, instance.arguments);
	self.restore_names(generic.names);
	self.privacy = false;
	self.start_function(generic.keyword.expanded_from(instance.origin), instance.function);
	self.program.functions.push(instance.function);
	self.bind_parameters(instance.function, &instance.params);
	self.push_buffer(with_end(generic, generic.words.array_view()[generic.body..], instance.origin));
	return true;
}

fn void Parser.generic_without_types(&self, Token* token, Symbol* symbol) @noreturn
{
	Generic* generic = self.generics.get(symbol.name)!!;
	report(token, GENERIC_WITHOUT_TYPES, "the generic %s `%s` needs its types", what_generic(generic.keyword), token.text);
	note(generic.name.loc, "`%s` is declared here", token.text);
	DString example;
	example.tinit();
	foreach (i, parameter : generic.parameters) example.append(i ? ",int" : "int");
	help("give them between brackets, for example `%s[%s]`", token.text, example.str_view());
	abort_compilation();
}
