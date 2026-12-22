module thrust;
import std::collections, std::io::file, std::io::path, std::os, libc;

const String FILE_EXT = ".thrt";

enum SymbolKind : char (String label)
{
	MACRO    { "macro" },
	MEMORY   { "alloc" },
	BINDING  { "binding" },
	FUNCTION { "function" },
	CONST    { "constant" },
	TYPE     { "type" },
	GENERIC  { "generic function" },
	GENERIC_TYPE { "generic type" },
	NAMESPACE { "namespace" },
	PACK      { "type pack" },
}

struct Member
{
	String   name;
	DataType type;
	long     offset;
}

struct Field
{
	String   name;
	DataType type;
	long     offset;
	Token*   token;  // Where the member or the enumerator is declared, null for the built-in ones.
}

<*
 A word of the program and the declaration that it names, for the editor.
*>
struct Reference
{
	Loc    use;
	Token* definition;
	String info;        // Markdown shown on hover, without the documentation.
	bool   documented;  // The comment above the definition documents it.
}

// Filled only when `recording`, by the compilations of the language server; in temporary memory.
List{Reference} references;
bool recording;

<*
 Records that `use`, or its part of `len` bytes from `start`, names `symbol`.
*>
fn void Parser.refer(&self, Token* use, Symbol* symbol, sz start = 0, sz len = -1)
{
	if (!recording || !symbol.token) return;
	// `Self` in the declaration of a model is bound to the model, whose methods are not all read yet.
	String info = use.text == "Self" && symbol.model ? code_block("Self", string::tformat("the type that satisfies the model `%s`", symbol.name)) : self.about(symbol);
	mark(use, symbol.token, info, symbol.kind != BINDING, start, len);
}

<*
 Records that a part of `use` names the member or the enumerator `field` of `owner`. One declared on the
 line of its owner shares the comment of the owner, which does not document it.
*>
fn void Parser.refer_field(&self, Token* use, Symbol* owner, Field* field, sz start, sz len)
{
	if (!recording || !field.token) return;
	bool documented = !owner.token || owner.token.loc.line != field.token.loc.line || owner.token.loc.file != field.token.loc.file;
	mark(use, field.token, about_field(owner, field), documented, start, len);
}

fn void mark(Token* use, Token* definition, String info, bool documented, sz start, sz len)
{
	if (start < 0) return;
	Loc loc = use.loc;
	loc.col += (int)start;
	if (len >= 0) loc.len = (int)len;
	references.push({ loc, definition, info, documented });
}

struct Symbol
{
	SymbolKind     kind;
	Token*         token;
	String         name;
	List{Token*}   body;
	List{Member}   members;
	List{Field}    fields;
	long           size;
	long           align;
	sz             spill;
	bool           is_struct;
	Function*      function;
	Symbol*        declared;
	DataType       type;
	long           value;
	String         text;
	String         deprecated;
	bool           predefined;
	bool           parameter;  // A type parameter of a generic, bound to a type for an instance.
	String         space;      // The namespace where it is declared, empty for the global names.
	bool           is_private; // Seen only in `space`.
	Model*         model;      // Of a `model`, a struct of the table of the methods and the address of the value.
	Generic*       origin;     // The generic struct or union of an instance, with its types.
	Symbol*[]      arguments;
	String         global;     // An `alloc` of the compiler in a global of its own, such as `thrust.argv`.
}

struct Shadow
{
	String name;
	Symbol previous;
	bool   existed;
}

struct Param
{
	Token*  name;
	Symbol* type;
}

struct Parser
{
	List{GenericOperator}   generic_operators;
	Program                 program;
	Options*                options;
	Target*                 target;
	List{Stream*}           streams;
	HashMap{String, bool}   defines;
	HashMap{String, bool}   multiple;
	HashMap{String, Package*} packages; // The dependency that each file comes from, by its path.
	bool                      tested;   // The runner of `thrust test` was added.
	Pending                 pending;
	Evaluation*             evaluation;
	List{sz}                blocks;
	List{Shadow}            shadows;
	List{sz}                scopes;
	List{Symbol*}           pointers;
	long                    bytes;
	int                     bits;
	long                    binding_count;
	HashMap{String, Symbol} symbols;
	HashMap{String, Symbol} locals;
	List{String}            included;
	String[]                search_paths;
	int                     expansion_limit;
	Function*               current;
	long                    frame;
	long                    iota;
	long                    depth;
	HashMap{String, Generic*} generics;
	List{Instance}          instances;
	sz                      instanced;
	List{Shadow}            bound;
	List{Space}             spaces;
	List{Use}               uses;
	bool                    privacy;  // The declaration being read is `private`.
	Token*                  last;     // The last word read, where an error of a name is reported.
	List{Names}             outer;
	List{Deferred}          deferred; // Of the blocks open in the function.
	Token*                  returning; // The `ret` read again after the deferred code.
	List{Claim}             claims;   // The `is` of the types, checked once the program is read.
	HashMap{String, bool}   claimed;  // `<model>|<type>` for each type that says it is the model, or one of its descendants.
	List{PendingHook}       hooks;    // The pragmas `atinit` and `atexit`, resolved after the file.    // Those of the code that instantiates a generic, see `enter_generic`.
}

fn Program parse_file(String path, Options* options, Target* target)
{
	return parse_source(path, read_source(path), options, target);
}

<*
 A parser of the files of `path`, with the built-in types and the predefined names.
*>
fn Parser* new_parser(String path, Options* options, Target* target)
{
	Parser* parser = mem::tnew(Parser, {
		.options = options, .target = target, .search_paths = options.include_paths.array_view(),
		.expansion_limit = options.expansion_limit, .bits = target.bits, .bytes = target.bits / 8,
	});
	parser.program.word = target.bits / 8;
	parser.program.entry = options.entry;
	parser.program.path = path;
	parser.symbols.init(tmem);
	parser.locals.init(tmem);
	parser.defines.init(tmem);
	parser.multiple.init(tmem);
	parser.packages.init(tmem);
	parser.generics.init(tmem);
	parser.claimed.init(tmem);
	reset_types();
	begin_compilation(options.error_limit);
	references.tinit();
	parser.define_str(target.bits / 8);
	DataType[*] builtins = { INT, UINT, PTR, BOOL, INT8, INT16, int_type(32, true, target.bits), int_type(64, true, target.bits), UINT8, UINT16, int_type(32, false, target.bits), int_type(64, false, target.bits), FLOAT32, FLOAT64, VA_LIST, CVA_LIST };
	String[*] names = { "int", "uint", "ptr", "bool", "int8", "int16", "int32", "int64", "uint8", "uint16", "uint32", "uint64", "float32", "float64", "va_list", "Cva_list" };
	foreach (i, type : builtins)
	{
		List{Member} members;
		members.push({ "", type, 0 });
		long size = type.bytes(parser.bytes);
		parser.symbols.set(names[i], { .kind = TYPE, .name = names[i], .members = members, .type = type, .size = size, .align = size });
	}
	foreach (name : options.defines) parser.defines.set(name, true);
	parser.predefine_all();
	parser.declare_predefined();
	return parser;
}

fn Program parse_source(String path, String source, Options* options, Target* target)
{
	Parser* parser = new_parser(path, options, target);
	// It outlives the parse: the methods of generic structs are instantiated while the program is lowered.
	method_parser = parser;
	parser.included.push(canonical_path(path));
	parser.push_file(path, source);
	// Read before the file.
	if (options.prelude.len()) parser.push_buffer(options.prelude.array_view());
	// Read first: as crt1.o in C, the start of an executable comes from the standard library.
	// A library gets `std/crt/library`, that fills `#v` and `#e` in a C program.
	if (!options.freestanding && target.hosted()) parser.push_buffer(crt_words(options.library ? "std/crt/library" : "std/crt"));
	JmpBuf point;
	compilation.recovery = &point;
	bool instancing;
	if (libc::setjmp(&point)) parser.recover();
	// The bodies of the generic functions are compiled after the file, once per instance.
	do
	{
		while (try token = parser.next()) parser.parse(token);
		if (instancing) continue;
		if (completion_point) parser.notice_end();
		parser.discard_pragmas();
		parser.resolve_hooks();
		if (options.library) parser.program.arguments = parser.function_named("std::crt::arguments");
		if (try block = parser.blocks.pop())
		{
			Token* opener = parser.program.ops[block].token;
			String what = opener.kind == KEYWORD ? string::tformat("the `%s` block", opener.text) : string::tformat("the function `%s`", opener.text);
			report(opener, UNCLOSED_BLOCK, "%s is never closed", what);
			help("close it with `end`, every block ends with one");
			abort_compilation();
		}
		if (!instancing && options.tests.len && !parser.tested) parser.test_runner();
		instancing = true;
	}
	while (parser.next_instance() || parser.check_claims());
	compilation.recovery = null;
	return parser.program;
}

fn bool only_top_level(Keyword keyword)
{
	switch (keyword)
	{
		case MACRO: case CONST: case STRUCT: case UNION: case ENUM: case TYPE: case ALIAS: case FUNCTION: case EXTERN: case OPERATOR: case MODEL:
		case NAMESPACE: case USE: case PRIVATE: case TEST: return true;
		default: return false;
	}
}

<*
 Skips what is left of the definition where an error happened, up to the `end` that
 closes it, then the next declaration. The function stays known to its callers but is not compiled.
*>
fn void Parser.recover(&self)
{
	if (self.current) self.current.failed = true;
	self.unbind();
	self.blocks.clear();
	self.scopes.clear();
	self.shadows.clear();
	self.locals.clear();
	self.current = null;
	self.frame = 0;
	self.evaluation = null;
	self.pending = {};
	if (self.outer.len()) self.restore_names(self.outer[0]);
	self.outer.clear();
	self.privacy = false;
	self.deferred.clear();
	self.returning = null;
	// The rest of a macro or of a condition belongs to what failed.
	while (self.streams.len() > 0 && !self.streams[self.streams.len() - 1].lexer) self.streams.pop()!!;
	bool outside;
	while (true)
	{
		long before = self.depth;
		Token*? next = self.next();
		if (catch next) break;
		Token* token = next;
		if (token.kind != KEYWORD) continue;
		// `next` already counted the word: an `alloc` outside of any block leaves one open.
		bool global = ((token.keyword == MEMORY || token.keyword == ASM) && (self.depth == 1 || outside)) || (token.keyword == INCLUDE && (!self.depth || outside));
		if (only_top_level(token.keyword) || global)
		{
			// A declaration ends what failed even if its blocks were left open; it is read again.
			self.depth = opens_block(token.keyword) ? 1 : 0;
			self.unread(token);
			return;
		}
		// Once the blocks are closed only a declaration can follow: the rest still belongs to what failed,
		// such as the `end` of a block that the error did not open or the words after a function type.
		if (token.keyword == END && !self.depth)
		{
			// An `end` that closes no block, at the top of a namespace, closes it.
			if (before == 0 && self.spaces.len())
			{
				self.unread(token);
				return;
			}
			outside = true;
		}
	}
}

fn sz Parser.here(&self) @inline => self.program.ops.len();

fn void Parser.emit(&self, OpKind kind, Token* token, long operand = 0, Function* function = null)
{
	self.program.ops.push({ .kind = kind, .token = token, .operand = operand, .function = function });
}

fn void Parser.emit_push(&self, Token* token, DataType type, long value)
{
	self.program.ops.push({ .kind = PUSH, .token = token, .type = type, .operand = value });
}

fn Token* Parser.expect(&self, Token* after, TokenKind kind, String what)
{
	Token*? token = self.next();
	if (catch token) fail(after, EXPECTED_TOKEN, "expected %s %s but found nothing", article(what), what);
	if (token.kind != kind) fail(token, EXPECTED_TOKEN, "expected %s %s but found %s", article(what), what, token.kind.label);
	return token;
}

fn void Parser.top_level(&self, Token* keyword)
{
	if (!self.current) return;
	report(keyword, TOP_LEVEL_ONLY, "`%s` is not allowed inside a function", keyword.text);
	note(self.current.token.loc, "the function `%s` starts here", self.current.name);
	help("declare it outside of the function, before it or after its `end`");
	abort_compilation();
}

fn Symbol* Parser.conflict(&self, String name, bool local, bool shadow)
{
	if (local && !shadow) if (try symbol = self.locals.get_ref(name)) return symbol;
	if (try symbol = self.lookup(name)) if (!local || symbol.kind != MEMORY) return symbol;
	return null;
}

fn void Parser.check_new(&self, Token* name, bool local = false, bool shadow = false)
{
	if (@ok(find_intrinsic(name.text)))
	{
		report(name, INTRINSIC_NAME, "`%s` is an intrinsic word and cannot be redefined", name.text);
		help("choose another name");
		abort_compilation();
	}
	if (!local && name.text.contains("::"))
	{
		report(name, QUALIFIED_NAME, "a declared name cannot contain `::`");
		help("declare it inside a namespace: `namespace <name> ... end`");
		abort_compilation();
	}
	// A declaration hides the names of the enclosing namespaces, only its own namespace must not have it.
	Symbol* previous = local ? self.conflict(name.text, local, shadow) : self.symbols.get_ref(self.qualified(name.text)) ?? null;
	if (!previous || previous.predefined) return;
	// A parameter or a binding hides the names declared outside of the function, wherever they are; not a macro, which
	// would replace it.
	if (shadow && previous.kind != MACRO)
	{
		if (self.in_library(name)) return;
		warn(name, HIDDEN_NAME, "the binding `%s` hides %s %s of the same name", name.text, article(previous.kind.label), previous.kind.label);
		if (previous.token) note(previous.token.loc, "declared here");
		help("rename the binding, or reach the declaration by its full name, with its namespace");
		return;
	}
	report(name, REDEFINITION, "`%s` is already defined as %s %s", name.text, article(previous.kind.label), previous.kind.label);
	if (previous.token) note(previous.token.loc, "first defined here");
	help("choose another name, or remove one of the definitions");
	abort_compilation();
}

<*
 Whether the code of `token` is in the standard library.
*>
fn bool Parser.in_library(&self, Token* token) => in_library_file(token.loc.file, self.options.library_paths);

<*
 Whether `file` is in one of the directories `paths`, the two compared as absolute paths: `build/lib` holds
 `/home/me/thrust/build/lib/std/io.thrt`.
*>
fn bool in_library_file(String file, String[] paths)
{
	String absolute = canonical_path(file);
	foreach (raw : paths)
	{
		String path = canonical_path(raw);
		if (absolute.len > path.len && absolute.starts_with(path) && absolute[path.len] == '/') return true;
	}
	return false;
}

<*
 Every word that the code can use here, for suggestions.
*>
fn String[] Parser.known_words(&self)
{
	List{String} names;
	names.tinit();
	names.push_all(self.symbols.tkeys());
	names.push_all(self.locals.tkeys());
	foreach (intrinsic : Intrinsic::values) names.push(intrinsic.word);
	foreach (keyword : Keyword::values) names.push(keyword.word);
	return names.array_view();
}

fn String[] Parser.known_types(&self)
{
	List{String} names;
	names.tinit();
	self.symbols.@each(; String name, Symbol symbol)
	{
		if (symbol.kind == TYPE) names.push(name);
	};
	return names.array_view();
}

fn void Parser.unknown_word(&self, Token* token, String what = "word") @noreturn
{
	report(token, UNKNOWN_WORD, "unknown %s `%s`", what, token.text);
	suggest(token.text, self.known_words());
	abort_compilation();
}

fn void Parser.unknown_type(&self, Token* token, String name, String where = "") @noreturn
{
	report(token, UNKNOWN_TYPE, "unknown type name `%s`%s", name, where);
	suggest(name, self.known_types());
	abort_compilation();
}

fn Symbol* Parser.type_named(&self, Token* name)
{
	name = self.joined(name);
	if (try instance = self.generic_type(name, 0, name.text)) return instance;
	Symbol*? symbol = self.lookup_type(name.text);
	if (catch symbol) self.unknown_type(name, name.text);
	if (symbol.kind == GENERIC_TYPE) self.generic_without_types(name, symbol);
	if (symbol.kind != TYPE) not_a_type(name, name.text, symbol);
	self.refer(name, symbol);
	return symbol;
}

fn void not_a_type(Token* token, String name, Symbol* symbol) @noreturn
{
	if (symbol.kind == PACK) pack_alone(token, name, symbol);
	report(token, NOT_A_TYPE, "`%s` is %s %s, not a type", name, article(symbol.kind.label), symbol.kind.label);
	help("the types are the built-in ones and those declared with `struct`, `union`, `enum`, `type` and `alias`");
	abort_compilation();
}

<*
 The file ended before the `end` of a definition.
*>
fn void unclosed_definition(Token* at, String message) @noreturn
{
	report(at, UNCLOSED_BLOCK, "%s", message);
	help("close it with `end`, every definition ends with one");
	abort_compilation();
}

fn void Parser.expand(&self, Token* word, Symbol* definition)
{
	if (word.depth >= self.expansion_limit) self.expansion_limit_reached(word, "macro");
	Token*[] expansion = mem::talloc_array(Token*, definition.body.len());
	foreach (i, token : definition.body)
	{
		expansion[i] = token.expanded_from(word);
		if (definition.predefined) expansion[i].loc = word.loc;
	}
	self.push_buffer(expansion);
	self.deprecation(word, definition);
}

fn void Parser.parse(&self, Token* token)
{
	bool declaration = token.kind == KEYWORD && (token.keyword == MACRO || token.keyword == CONST || token.keyword == FUNCTION || token.keyword == EXTERN || token.keyword == STRUCT || token.keyword == UNION || token.keyword == OPERATOR || token.keyword == PRIVATE);
	if (!declaration) self.discard_pragmas();
	switch (token.kind)
	{
		case INT: case CHAR: self.emit_push(token, literal_type(token.number, token, self.bits), token.number);
		case FLOAT:  self.emit_push(token, FLOAT64, token.number);
		case STR:       self.program.ops.push({ .kind = PUSH_STR, .token = token, .text = token.str });
		case CSTR:      self.program.ops.push({ .kind = PUSH_CSTR, .token = token, .text = token.str });
		case WORD:      self.word(token);
		case KEYWORD:   self.keyword(token);
		case MARK:      unreachable();
	}
}

fn void Parser.word(&self, Token* token)
{
	token = self.joined(token);
	if (!self.current && self.type_claims(token)) return;
	if (token.text.starts_with("@"))
	{
		DataType type = self.cast_type(token);
		Symbol* symbol = type.info().symbol;
		self.program.ops.push({ .kind = symbol && symbol.model ? MODEL_CAST : CAST, .token = token, .type = type, .space = self.here_space() });
		return;
	}
	if (self.arguments_word(token)) return;
	if (try intrinsic = find_intrinsic(token.text))
	{
		if (intrinsic == HERE)
		{
			String place = string::tformat("%s:%d:%d", token.loc.file, token.loc.line, token.loc.col);
			self.program.ops.push({ .kind = PUSH_STR, .token = token, .text = place });
		}
		else
		{
			self.program.ops.push({ .kind = INTRINSIC, .token = token, .intrinsic = intrinsic });
		}
		return;
	}
	if ((token.text.len > 1 && token.text[0] == ':' && token.text[1] != ':') || (token == method_token && token.text == ":")) return self.method_call(token);
	if (try function = self.generic_use(token) ?? self.method_use(token))
	{
		self.emit(CALL, token, function: function);
		return;
	}
	if (self.current && self.current.packs.contains(token.text)) return self.pack_values(token, token.text);
	if (try local = self.locals.get_ref(token.text))
	{
		self.refer(token, local);
		if (local.kind == BINDING) return self.push_binding(token, local);
		return self.push_memory(token, local, PUSH_LOCAL);
	}
	if (self.array_suffix(token)) return;
	if (self.member(token, token.text, false)) return;
	Symbol*? symbol = self.lookup(token.text);
	if (catch symbol)
	{
		Cell? enumerator = self.enumerator_cell(token);
		if (try enumerator)
		{
			self.emit_push(token, enumerator.type, enumerator.value);
			return;
		}
		if (self.accessor_sugar(token)) return;
		self.unknown_word(token);
	}
	self.refer(token, symbol);
	switch (symbol.kind)
	{
		case MACRO:    self.expand(token, symbol);
		case MEMORY:   self.push_memory(token, symbol, PUSH_MEM);
		case BINDING:  unreachable();
		case FUNCTION:
			self.deprecation(token, symbol);
			self.emit(CALL, token, function: symbol.function);
		case CONST:
			self.deprecation(token, symbol);
			if (symbol.type == STRING)
			{
				self.program.ops.push({ .kind = PUSH_STR, .token = token, .text = symbol.text });
			}
			else
			{
				self.emit_push(token, symbol.type, symbol.value);
			}
		case TYPE:     self.unknown_word(token);
		case GENERIC:  self.generic_without_types(token, symbol);
		case GENERIC_TYPE: self.unknown_word(token);
		case NAMESPACE: self.unknown_word(token);
		case PACK:     pack_alone(token, token.text, symbol);
	}
}

fn void Parser.keyword(&self, Token* token)
{
	switch (token.keyword)
	{
		case TRUE:     self.emit_push(token, BOOL, 1);
		case FALSE:    self.emit_push(token, BOOL, 0);
		case NULL:     self.emit_push(token, PTR, 0);
		case IF:       self.open(token, IF);
		case WHILE:    self.open(token, WHILE);
		case DO:       self.go(token);
		case ELIF:     self.branch(token, ELIF);
		case ELSE:     self.branch(token, ELSE);
		case END:      self.end(token);
		case RET:
			if (!self.current) self.function_only(token);
			if (self.returning != token && self.run_deferred(0, token, true))
			{
				self.returning = token;
				return;
			}
			self.returning = null;
			self.emit(RETURN, token);
		case SIZEOF:   self.emit_push(token, INT, self.type_expr(self.expect_type(token)).size);
		case ALIGNOF:  self.emit_push(token, INT, self.type_expr(self.expect_type(token)).align);
		case ADDROF:   self.addrof(token);
		case FUNCALL:  self.program.ops.push({ .kind = FUNCALL, .token = token });
		case OFFSETOF: self.emit_push(token, INT, self.offset_of(token));
		case LET:      self.bindings(token);
		case PEEK:     self.bindings(token);
		case MEMORY:   self.alloc(token);
		case ISTYPE:   self.istype(token);
		case ASSERT:   self.static_assert(token);
		case MACRO:    self.define_macro(token);
		case CONST:    self.constant(token);
		case STRUCT:   self.struct_type(token);
		case UNION:    self.union_type(token);
		case AT:       self.at(token);
		case ALIAS:    self.define_alias(token);
		case TYPE:     self.define_type(token);
		case ENUM:     self.enumeration(token);
		case MODEL:    self.model(token);
		case OPERATOR: self.operator(token);
		case STRICT:   self.misplaced(token, "`strict` is only allowed in an `operator` declaration", "write it right after `operator`, for example `operator strict . int value ptr int target as ... end`");
		case INCLUDE:  self.include(token);
		case FUNCTION: self.function(token);
		case EXTERN:   self.external(token);
		case NAMESPACE: self.open_namespace(token);
		case USE:      self.use_namespace(token);
		case PRIVATE:  self.private_declaration(token);
		case DEFER:    self.deferral(token);
		case TRY:      self.try_word(token);
		case TEST:     self.test_block(token);
		case ASSERTION: self.assertion(token);
		case ASM:      self.asm_block(token);
		case TYPEID:   self.emit_push(token, int_type(64, false, self.bits), type_id(self.type_expr(self.expect_type(token)).type));
		case VA_INIT:
			if (!self.current) self.function_only(token);
			self.open(token, VA_OPEN);
		case EACH:     self.each(token);
		case COUNTOF:  self.emit_push(token, INT, self.countof(token));
		case VA_REBIND:
			if (!self.current) self.function_only(token);
			self.emit(VA_REBIND, token);
		case FLATOUT:
			if (!self.current) self.function_only(token);
			self.emit(FLATOUT, token);
		case UNWRAP:
			if (!self.current) self.function_only(token);
			self.program.ops.push({ .kind = UNWRAP, .token = token });
		case IN:
			self.misplaced(token, "keyword `in` is only supported in `let` and `peek` bindings", "`in` ends the names of a binding, for example `let int a int b in ... end`");
		case OFFSET: case RESET:
			self.misplaced(token, string::tformat("keyword `%s` is only supported in compile time expressions", token.text), "use it in the expression of a `const`, for example `const SIZE offset end`");
		case AS: case ARROW:
			self.misplaced(token, string::tformat("keyword `%s` is only supported in function signatures and aliases", token.text), "it belongs in `fn name <parameters> -> <results> as`, `alias <type> as <name>` or `type <type> as <name>`");
	}
}

fn void Parser.misplaced(&self, Token* token, String message, String advice) @noreturn
{
	report(token, MISPLACED_KEYWORD, "%s", message);
	help("%s", advice);
	abort_compilation();
}

fn void Parser.function_only(&self, Token* token) @noreturn
{
	report(token, FUNCTION_ONLY, "`%s` is only allowed inside a function", token.text);
	help("move it into the body of a function, between `as` and `end`");
	abort_compilation();
}

fn void Parser.stray_go(&self, Token* token) @noreturn
{
	report(token, GO_WITHOUT_CONDITION, "`go` is not preceded by `if`, `during` or `elif`");
	help("`go` ends a condition: `if <condition> go ... end` or `during <condition> go ... end`");
	abort_compilation();
}

fn void Parser.stray_branch(&self, Token* at, String fmt, args...) @noreturn
{
	report(at, BRANCH_WITHOUT_GO, fmt, ...args);
	help("write the branches as `if <condition> go ... elif <condition> go ... else ... end`");
	abort_compilation();
}

fn void Parser.open(&self, Token* token, OpKind kind)
{
	self.blocks.push(self.here());
	self.emit(kind, token);
}

fn void Parser.go(&self, Token* token)
{
	sz? head = self.blocks.pop();
	if (catch head) self.stray_go(token);
	OpKind kind = self.program.ops[head].kind;
	if (kind != WHILE && kind != IF && kind != ELIF) self.stray_go(token);
	self.blocks.push(self.here());
	self.emit(DO, token, head);
}

<*
 Closes the `go` block before an `elif` or `else`. The new op links backwards to
 the previous `elif`, so that `end` can patch the whole chain of jumps at once.
*>
fn void Parser.branch(&self, Token* token, OpKind kind)
{
	if (self.run_deferred(self.blocks.len(), token, false)) return;
	sz? go_ip = self.blocks.pop();
	if (catch go_ip) self.stray_branch(token, "`%s` is not preceded by a `go` block", token.text);
	Op* go = &self.program.ops[go_ip];
	if (go.kind != DO) self.stray_branch(token, "`%s` can only close `go` blocks", token.text);
	sz head = go.operand;
	OpKind head_kind = self.program.ops[head].kind;
	if (head_kind != IF && head_kind != ELIF) self.stray_branch(go.token, "`%s` can only close `go` blocks preceded by `if` or `elif`", token.text);
	go.operand = self.here() + 1;
	self.blocks.push(self.here());
	self.emit(kind, token, head_kind == ELIF ? head : NO_ADDR);
}

fn void Parser.patch_chain(&self, sz first, sz target)
{
	for (sz i = first; i != NO_ADDR;)
	{
		Op* op = &self.program.ops[i];
		i = op.operand;
		op.operand = target;
	}
}

fn void Parser.close_scope(&self)
{
	sz mark = self.scopes.pop()!!;
	while (self.shadows.len() > mark)
	{
		Shadow shadow = self.shadows.pop()!!;
		if (shadow.existed)
		{
			self.locals.set(shadow.name, shadow.previous);
		}
		else
		{
			(void)self.locals.remove(shadow.name);
		}
	}
}

fn void Parser.end(&self, Token* token)
{
	if (self.run_deferred(self.blocks.len(), token, false)) return;
	sz? block = self.blocks.pop();
	if (catch block)
	{
		if (self.close_namespace()) return;
		report(token, UNMATCHED_END, "`end` does not close any block");
		help("remove it, or look for the block that ended earlier than you meant");
		abort_compilation();
	}
	Op* open = &self.program.ops[block];
	sz target = self.here() + 1;
	switch (open.kind)
	{
		case BIND: case PACK:
			self.close_scope();
		case DEFER:
			self.emit(DEFER_END, token);
		case AT_OPEN:
			self.emit(INDEX, token, block);
		case FRAME:
			open.operand = self.frame;
			Function* function = self.current;
			self.current = null;
			self.frame = 0;
			self.locals.clear();
			self.emit(RETURN, token);
			function.last = self.here() - 1;
		case VA_OPEN:
			self.emit(VA_CLOSE, token, block);
		case ASSERT_OPEN:
			self.emit(ASSERT_CHECK, token, block);
			self.program.ops[self.here() - 1].text = open.text;
		case ELSE:
			self.patch_chain(block, target);
			self.emit(END, token, target);
		case DO:
			sz head = open.operand;
			OpKind head_kind = self.program.ops[head].kind;
			open.operand = target;
			if (head_kind == ELIF) self.patch_chain(head, target);
			self.emit(END, token, head_kind == WHILE ? head : target);
		default:
			report(open.token, BLOCK_WITHOUT_GO, "`%s` has no `go` between its condition and its body", open.token.text);
			note(token.loc, "the block ends here");
			help("write it as `%s <condition> go ... end`", open.token.text);
			abort_compilation();
	}
}
