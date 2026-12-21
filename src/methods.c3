module thrust;
import std::collections, libc;

<*
 A method of a type: a function named `Type:name` whose last parameter, the receiver, is the type or a
 pointer to it. `:name` calls the method of the type of the value on top of the stack.
*>
struct Method
{
	DataType  type;
	String    name;
	Function* function;
	bool      pointer;     // The receiver is a pointer to the type.
	String    space;       // The namespace of the declaration, for `private`.
	bool      is_private;
	bool      from_body;   // Made from the body of a method of a model.
}

// The parser of the program being compiled: the methods of generic structs are instantiated when their
// receiver is known, while the program is lowered.
Parser* method_parser;

<*
 The `:` of `Point:norm` or `:norm`, not one of a `::`.
*>
fn sz? method_colon(String text)
{
	sz i = text.len;
	while (i > 0)
	{
		i--;
		if (text[i] != ':') continue;
		if (i > 0 && text[i - 1] == ':')
		{
			i--;
			continue;
		}
		if (i + 1 < text.len && text[i + 1] == ':') continue;
		return i;
	}
	return NOT_FOUND~;
}

fn bool space_contains(String here, String space) => here == space || (here.starts_with(space) && here[space.len..].starts_with("::"));

<*
 `fn Point:norm … Point self -> … as … end`, or `fn List[T]:push … ptr List[T] self as … end`.
*>
fn void Parser.method(&self, Token* keyword, Token* name, sz colon, Pending* pending)
{
	String owner_text = name.text[:colon];
	String method = name.text[colon + 1..];
	if (!is_identifier(method))
	{
		report(name, FUNCTION_NAME, "method names can only contain letters, digits and `_`");
		help("write it `<type>:<name>`, for example `Point:norm`");
		abort_compilation();
	}
	Token* owner_token = self.renamed(name, owner_text);
	owner_token.loc.len = (int)owner_text.len;
	if (try open = owner_text.index_of_char('['))
	{
		Symbol* owner = self.method_owner(owner_token, owner_text[:open], true);
		self.reject_pragmas(pending, keyword, false, true);
		return self.generic_declaration(keyword, owner_token, pending, method, owner);
	}
	Symbol* owner = self.method_owner(owner_token, owner_text, false);
	String key = string::tformat("%s:%s", owner.name, method);
	if (owner.type == VA_LIST && is_va_method(method))
	{
		report(name, REDEFINITION, "the method `%s` is built into the language", key);
		help("choose another name: `va_list` has `:len`, `:type`, `:type_name`, `:get[T]`, `:is[T]` and `:as[M]`");
		abort_compilation();
	}
	self.new_method(name, key);
	self.reject_pragmas(pending, keyword, true, true);
	Function* function = self.open_function(keyword, name, pending);
	function.name = key;
	List{Param} params;
	DString header;
	header.tinit();
	header.appendf("fn %s", key);
	function.signature = self.signature(AS, &params, name, &header);
	bool pointer = self.receiver(name, owner, params.array_view(), method);
	self.program.functions.push(function);
	self.declare(key, { .kind = FUNCTION, .token = name, .function = function, .text = header.str_view(), .deprecated = pending.deprecated });
	self.program.methods.push({ owner.type, method, function, pointer, self.here_space(), self.privacy, false });
	self.bind_parameters(function, &params);
}

<*
 The type of `Type:name`, a generic struct or union when `generic`.
*>
fn Symbol* Parser.method_owner(&self, Token* token, String text, bool generic)
{
	Symbol*? owner = self.lookup_type(text);
	if (catch owner) self.unknown_type(token, text, " of the method");
	self.refer(token, owner, 0, text.len);
	if (generic ? owner.kind == GENERIC_TYPE : owner.kind == TYPE) return owner;
	report(token, METHOD_TYPE, "`%s` is %s %s, %s", text, article(owner.kind.label), owner.kind.label, generic ? "not a generic struct or union" : "methods belong to types");
	if (owner.token) note(owner.token.loc, "`%s` is defined here", text);
	if (owner.kind == GENERIC_TYPE)
	{
		help("the methods of a generic struct or union name its type parameters, for example `fn %s[T]:<name>`", text);
	}
	else
	{
		help(generic ? "write the types between brackets only for a generic struct or union: `fn List[T]:push`" : "write the name of a type before `:`, for example `fn Point:norm`");
	}
	abort_compilation();
}

fn void Parser.new_method(&self, Token* name, String key)
{
	Symbol*? previous = self.symbols.get_ref(key);
	if (catch previous) return;
	report(name, REDEFINITION, "the method `%s` is already defined", key);
	if (previous.token) note(previous.token.loc, "first defined here");
	help("choose another name, or remove one of the definitions");
	abort_compilation();
}

<*
 Whether the receiver of a method of `owner`, its last parameter, is a pointer.
*>
fn bool Parser.receiver(&self, Token* name, Symbol* owner, Param[] params, String method)
{
	if (params.len)
	{
		DataType type = params[^1].type.type;
		if (type == owner.type) return false;
		if (type == pointer_to(owner.type)) return true;
	}
	Token* at = params.len ? params[^1].name : name;
	report(at, METHOD_RECEIVER, "the last parameter of a method of `%s` must be its receiver, a `%s` or a `ptr %s`", owner.name, owner.name, owner.name);
	help("`:%s` finds the method by the type on top of the stack: end the parameters with `%s self` or `ptr %s self`", method, owner.name, owner.name);
	abort_compilation();
}

<*
 The function that a word such as `Point:norm` or `List[int]:push` names; not found for other words.
*>
fn Function*? Parser.method_use(&self, Token* token)
{
	sz? colon = method_colon(token.text);
	if (catch colon) return NOT_FOUND~;
	if (!colon) return NOT_FOUND~;
	String owner_text = token.text[:colon];
	String method = token.text[colon + 1..];
	Symbol*? owner = self.generic_type(token, 0, owner_text) ?? self.lookup_type(owner_text);
	if (catch owner) return NOT_FOUND~;
	if (owner.kind != TYPE) return NOT_FOUND~;
	String key = string::tformat("%s:%s", owner.name, method);
	if (owner.origin)
	{
		// Checked before the instance is made, whose body is read meanwhile.
		if (try declared = self.symbols.get_ref(string::tformat("%s:%s", owner.origin.full, method))) self.visible(declared);
		if (try function = self.method_instance(token, owner, method)) return function;
	}
	Symbol*? symbol = self.symbols.get_ref(key);
	if (catch symbol) self.no_method(token, owner.name, owner.type, method);
	self.visible(symbol);
	self.refer(token, symbol, colon + 1, method.len);
	return symbol.function;
}

<*
 The method `method` of `owner`, an instance of a generic struct, made the first time; not found when the
 generic struct has no such method.
*>
fn Function*? Parser.method_instance(&self, Token* use, Symbol* owner, String method)
{
	Generic*? generic = self.generics.get(string::tformat("%s:%s", owner.origin.full, method));
	if (catch generic) return NOT_FOUND~;
	Symbol* declared = self.symbols.get_ref(generic.full)!!;
	return self.made_method(use, generic, owner, method, owner.arguments, declared.space, declared.is_private);
}

<*
 The method `method` of `owner` that `generic` makes with its type parameters bound to `arguments`, made the first
 time.
*>
fn Function* Parser.made_method(&self, Token* use, Generic* generic, Symbol* owner, String method, Symbol*[] arguments, String space, bool is_private)
{
	String name = string::tformat("%s:%s", owner.name, method);
	if (try existing = self.symbols.get_ref(name)) return existing.function;
	self.instantiate(use, generic, name, arguments);
	Instance* instance = &self.instances[self.instances.len() - 1];
	bool pointer = self.receiver(instance.function.token, owner, instance.params.array_view(), method);
	self.program.methods.push({ owner.type, method, instance.function, pointer, space, is_private, false });
	return instance.function;
}

fn void Parser.no_method(&self, Token* token, String type_name, DataType type, String method) @noreturn
{
	report(token, UNKNOWN_METHOD, "the type `%s` has no method `%s`", type_name, method);
	List{String} names;
	names.tinit();
	foreach (&candidate : self.program.methods) if (candidate.type == type) names.push(candidate.name);
	suggest(method, names.array_view());
	help("declare it as `fn %s:%s … %s self as … end`, or `ptr %s self` to change the value in place", type_name, method, type_name, type_name);
	abort_compilation();
}

<*
 `:name`: the method is chosen while lowering, from the type on top of the stack.
*>
fn void Parser.method_call(&self, Token* token)
{
	String method = token.text[1..];
	// `:get[int]`: the methods of `va_list` that read a type.
	DataType argument = NO_TYPE;
	Symbol* option;
	if (try open = method.index_of_char('['))
	{
		if (!method.ends_with("]")) bad_type_arguments(token, string::tformat("`%s` does not end with `]`", token.text));
		Symbol*[] types = self.type_arguments(token, open + 2, method[open + 1:method.len - open - 2]);
		if (types.len != 1) bad_va_method(token, string::tformat("`%s` takes one type between brackets", token.text));
		argument = types[0].type;
		method = method[:open];
		if (method == "as") option = self.model_option(token, types[0]);
	}
	// The editor completes the name being typed, once the type on the stack is known.
	if (!is_identifier(method) && token != method_token)
	{
		report(token, FUNCTION_NAME, "`%s` is not a method name", method);
		help("a method call is `:` and the name of the method, for example `:norm`");
		abort_compilation();
	}
	self.program.ops.push({ .kind = METHOD, .token = token, .text = method, .space = self.here_space(), .type = argument, .operand = argument != NO_TYPE ? 1 : 0, .symbol = option });
}

<*
 The method `name` of `type` for a call from the namespace `space`: those of the generic structs are
 instantiated now, the parser going on with the bodies of the new functions.
*>
fn Method* Program.find_method(&self, DataType type, String name)
{
	foreach (&candidate : self.methods) if (candidate.type == type && candidate.name == name) return candidate;
	return null;
}

fn void Lowerer.call_method(&self, Op* op)
{
	Op call = *op;
	Program* program = self.unit.program;
	if (!self.stack.len()) missing_values(call.token, "`%s` calls a method of the value on top of the stack, but the stack is empty", call.token.text);
	Cell top = self.stack[self.stack.len() - 1];
	// A struct whose last member is a pointer is the receiver, not that pointer.
	bool pointer = !top.group && top.type.is_typed_pointer();
	DataType type = top.group ? (DataType)(top.group - 1) : pointer ? top.type.pointee() : top.type;
	if (call.token == method_token)
	{
		Symbol* owner = type.info().symbol;
		receiver = { true, type, pointer, !pointer && top.group && owner && owner.model ? owner : null };
	}
	if (type == VA_LIST && !pointer && is_va_method(call.text))
	{
		self.va_method(op);
		return;
	}
	if (!pointer && top.group && type.info().symbol && type.info().symbol.model && self.model_call(op, type.info().symbol)) return;
	if (call.operand) bad_va_method(call.token, string::tformat("only `:get`, `:is` and `:as` of `va_list` and `:as` of a model take a type between brackets, not `:%s` of `%s`", call.text, type.label()));
	Method* method = program.find_method(type, call.text);
	if (!method)
	{
		TypeInfo* info = type.info();
		if (info.symbol && info.symbol.origin)
		{
			method_parser.lower_instance(program, call.token, info.symbol, call.text);
			method = program.find_method(type, call.text);
		}
	}
	String type_name = type.label();
	if (!method) method_parser.no_method(call.token, type_name, type, call.text);
	if (method.is_private && !space_contains(call.space, method.space))
	{
		report(call.token, PRIVATE_NAME, "the method `%s:%s` is private to the namespace `%s`", type_name, call.text, method.space);
		note(method.function.token.loc, "it is declared here");
		help("only the code of `%s` can call it; remove `private` to share it", method.space);
		abort_compilation();
	}
	if (method.pointer != pointer)
	{
		report(call.token, RECEIVER_KIND, "the method `%s:%s` takes a `%s%s` but the top of the stack is a `%s`", type_name, call.text, method.pointer ? "ptr " : "", type_name, top.group ? type_name : top.type.label());
		note(method.function.token.loc, "it is declared here");
		help(method.pointer ? "push the address of the value: a `ptr %s`, such as the name of an `alloc` or a parameter `ptr %s`" : "read the value first, with `,` or `,%s`", type_name, type_name);
		abort_compilation();
	}
	// The editor shows the method chosen from the type on the stack.
	if (try symbol = method_parser.symbols.get_ref(method.function.name)) method_parser.refer(call.token, symbol, 1, call.text.len);
	call.kind = CALL;
	call.function = method.function;
	self.call(&call);
}

<*
 Instantiates a method of a generic struct while the program is lowered, and compiles the bodies of the
 functions it brings. `program` is the copy of the program being lowered.
*>
fn void Parser.lower_instance(&self, Program* program, Token* use, Symbol* owner, String method, ModelMethod* wanted = null, DataType type = NO_TYPE)
{
	self.@while_lowering(program)
	{
		// The body of a method of a model, for a type that has none of its name.
		if (wanted) (void)self.default_instance(use, type, wanted);
		if (wanted || @ok(self.method_instance(use, owner, method)))
		{
			while (self.next_instance()) while (try token = self.next()) self.parse(token);
		}
	};
}

<*
 Runs `body` with the parser while the program is lowered: `program` is the copy of the program being lowered.
*>
macro void Parser.@while_lowering(&self, Program* program; @body())
{
	self.program = *program;
	JmpBuf point;
	JmpBuf* outer = compilation.recovery;
	compilation.recovery = &point;
	if (libc::setjmp(&point))
	{
		self.recover();
		*program = self.program;
		compilation.recovery = outer;
		abort_compilation();
	}
	@body();
	compilation.recovery = outer;
	*program = self.program;
}
