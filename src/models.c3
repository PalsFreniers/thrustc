module thrust;
import std::collections;

<*
 A model lists methods, those of the models it is first: a type that has all of them, each with the same signature
 and a pointer to the type as its receiver, satisfies it, whether it says so with `is` or not. A value of a model is
 a struct of two cells: the address of the table of the methods of the type of the value, then the address of the
 value. A table is the `typeid` of the type (8 bytes), a word left null, its name as a `str`, the addresses of the
 tables of the same type for the ancestors of the model, then the addresses of the methods in the order of the model.
 It starts as an entry of a `va_list` does, the address of the value in place of the null word: a model without
 methods nor ancestors takes the entry, or the table of another model, as its table, see `bare_model`.
*>
struct Model
{
	List{ModelMethod} methods;
	List{Symbol*}     ancestors; // The models it is, and theirs, each once.
}

struct ModelMethod
{
	String    name;
	Token*    token;
	Signature signature;  // Without the receiver; with `Self` the model itself, see `model_signature`.
	Symbol*   origin;     // The model that declares it.
	Token*[]  words;      // The signature and its `end` or `as`, read again for each type when it names `Self`.
	Generic*  generic;    // With `Self` or a body: `Self` is its type parameter, and its words those of a method.
	bool      uses_self;
	bool      has_body;   // A body used by the types that have no method of this name.
	String    space;
}

// `is <model>` after the name of a type, or a model that a type parameter wants, checked once the program is read.
struct Claim
{
	String   type;
	DataType known;       // The type when `type` is empty.
	Symbol*  model;
	Token*   token;
	Token*   bound;       // The `is` of the type parameter `parameter` of `generic`, for an instance.
	String   parameter;
	Generic* generic;
	String   space;       // Where it is written: a private method satisfies the model only there.
}

// What a value of a model knows without its methods.
const String[] MODEL_BUILT_IN = { "type", "type_name" };

<*
 `model <name> is <model> and … has fn <method> <parameters> -> <results> end … end`; a method may have a body,
 `fn <method> … as … end`, for the types that have no method of its name.
*>
fn void Parser.model(&self, Token* keyword)
{
	self.top_level(keyword);
	Token* name = self.expect(keyword, WORD, "model name");
	self.check_new(name);
	Token*? has = self.next();
	if (catch has) bad_model(name, "expected `has` after the name of the model but found nothing");
	List{Symbol*} parents;
	parents.tinit();
	List{Token*} places;
	places.tinit();
	if (has.kind == WORD && has.text == "is")
	{
		Token* after = has;
		while (true)
		{
			Token* parent = self.expect(after, WORD, "model name");
			parents.push(self.model_named(parent));
			places.push(parent);
			has = self.next() ?? null;
			if (!has) bad_model(parent, "expected `has` after the models of the model but found nothing");
			if (has.kind != WORD || has.text != "and") break;
			after = has;
		}
	}
	if (has.kind != WORD || has.text != "has") bad_model(has, string::tformat("expected `has` after the name of the model but found `%s`", has.text));
	long word = self.bits / 8;
	Model* model = mem::tnew(Model);
	Symbol* type = self.declare(self.qualified(name.text), { .kind = TYPE, .token = name, .is_struct = true, .size = 2 * word, .align = word, .model = model, .text = string::tformat("model %s", name.text) });
	type.type = structure_of(type);
	type.members.push({ "table", PTR, 0 });
	type.members.push({ "value", PTR, word });
	type.fields.push({ "table", PTR, 0, name });
	type.fields.push({ "value", PTR, word, name });
	foreach (i, parent : parents) model.inherit(parent, places[i], name);
	while (true)
	{
		Token*? popped = self.next();
		if (catch popped) unclosed_definition(name, "expected `end` at the end of the model definition");
		Token* token = popped;
		if (token.kind == KEYWORD && token.keyword == END) break;
		if (token.kind != KEYWORD || token.keyword != FUNCTION) bad_model(token, string::tformat("expected `fn` or `end` in the model but found `%s`", token.text));
		Token* method = self.expect(token, WORD, "method name");
		if (!is_identifier(method.text))
		{
			report(method, FUNCTION_NAME, "method names can only contain letters, digits and `_`");
			help("write the name alone, without the type: `fn area -> float64 end`");
			abort_compilation();
		}
		foreach (built_in : MODEL_BUILT_IN)
		{
			if (method.text != built_in) continue;
			report(method, MODEL_RESERVED, "`:%s` of a value of a model is built into the language", built_in);
			help("choose another name: a value of a model has `:type` and `:type_name`, those of its type");
			abort_compilation();
		}
		foreach (&existing : model.methods) if (existing.name == method.text) duplicate_member(method, "model");
		model.methods.push(self.model_method(token, method, type));
	}
}

<*
 The method after `fn <name>` of `model`: its words up to its `end`, the signature read now with `Self` the model.
*>
fn ModelMethod Parser.model_method(&self, Token* keyword, Token* method, Symbol* model)
{
	ModelMethod wanted = { .name = method.text, .token = method, .origin = model, .space = self.here_space() };
	List{Token*} words;
	words.tinit();
	sz arrow = -1;
	sz body = -1;
	int depth;
	Token* end;
	while (true)
	{
		Token*? popped = self.next();
		if (catch popped) unclosed_definition(method, "expected `end` at the end of the method of the model");
		Token* token = popped;
		if (token.kind == KEYWORD)
		{
			if (token.keyword == END && depth == 0)
			{
				end = token;
				break;
			}
			if (token.keyword == END) depth--;
			if (opens_block(token.keyword)) depth++;
			if (token.keyword == ARROW && depth == 0 && body < 0 && arrow < 0) arrow = words.len();
			if (token.keyword == AS && depth == 0 && body < 0) body = words.len();
		}
		words.push(token);
	}
	wanted.has_body = body >= 0;
	sz signature_end = wanted.has_body ? body : words.len();
	foreach (word : words.array_view()[:signature_end]) if (mentions(word.text, "Self")) wanted.uses_self = true;
	// The signature with what ends it, `end` or `as`.
	Token*[] signature = mem::talloc_array(Token*, signature_end + 1);
	signature[:signature_end] = words.array_view()[:signature_end];
	signature[signature_end] = wanted.has_body ? words[body] : end;
	wanted.words = signature;
	if (wanted.uses_self || wanted.has_body)
	{
		Generic* generic = mem::tnew(Generic, { .keyword = keyword, .name = method, .end = end, .limit = self.expansion_limit, .names = self.save_names() });
		generic.full = string::tformat("%s:%s", model.name, method.text);
		generic.parameters.push(self.renamed(method, "Self"));
		if (wanted.has_body)
		{
			// The receiver `ptr Self self`, last of the parameters.
			sz at = arrow >= 0 ? arrow : body;
			foreach (i, word : words)
			{
				if (i == at) foreach (String text : { "ptr", "Self", "self" }) generic.words.push(self.renamed(method, text));
				generic.words.push(word);
			}
			generic.body = body + 4;
		}
		else
		{
			foreach (word : words) generic.words.push(word);
		}
		wanted.generic = generic;
	}
	wanted.signature = self.model_signature(&wanted, model.type, method);
	return wanted;
}

<*
 Whether `name` is one of the names of `text`, such as `Self` in `ptr(Self)`.
*>
fn bool mentions(String text, String name)
{
	sz start;
	for (sz i = 0; i <= text.len; i++)
	{
		if (i < text.len && (text[i].is_alnum() || text[i] == '_')) continue;
		if (text[start:i - start] == name) return true;
		start = i + 1;
	}
	return false;
}

<*
 The signature of `wanted` without its receiver when the type is `type`: its words read again with `Self` bound
 to it when it names `Self`.
*>
fn Signature Parser.model_signature(&self, ModelMethod* wanted, DataType type, Token* use)
{
	// The model itself is the type while its declaration is read.
	if (!wanted.uses_self && type != wanted.origin.type) return wanted.signature;
	Symbol*[] arguments = mem::talloc_array(Symbol*, 1);
	arguments[0] = self.symbol_of(type);
	sz mark = wanted.generic ? self.bind(wanted.generic, arguments) : 0;
	if (wanted.generic) self.enter_generic(wanted.generic);
	self.push_buffer(type == wanted.origin.type ? wanted.words : expanded(wanted.words, use));
	List{Param} params;
	params.tinit();
	Keyword last = wanted.words[^1].keyword;
	Signature signature = self.signature(last, &params, wanted.token);
	if (wanted.generic) self.leave_generic();
	if (wanted.generic) self.unbind(mark);
	return signature;
}

<*
 Takes the methods and the ancestors of `parent`, the model that `place` names in the declaration of `name`.
*>
fn void Model.inherit(&self, Symbol* parent, Token* place, Token* name)
{
	Symbol*[] all = mem::talloc_array(Symbol*, parent.model.ancestors.len() + 1);
	all[0] = parent;
	all[1..] = parent.model.ancestors.array_view()[..];
	foreach (ancestor : all)
	{
		bool seen;
		foreach (other : self.ancestors) if (other == ancestor) seen = true;
		if (!seen) self.ancestors.push(ancestor);
	}
	foreach (&method : parent.model.methods)
	{
		bool seen;
		foreach (&have : self.methods)
		{
			if (have.name != method.name) continue;
			if (have.origin == method.origin)
			{
				seen = true;
				continue;
			}
			report(place, DUPLICATE_MEMBER, "the model `%s` would have two methods `%s`, one of `%s` and one of `%s`", name.text, method.name, have.origin.name, method.origin.name);
			note(have.token.loc, "one is declared here");
			note(method.token.loc, "the other one here");
			help("a model has the methods of its models: rename one of them");
			abort_compilation();
		}
		if (!seen) self.methods.push(*method);
	}
}

fn void bad_model(Token* token, String message) @noreturn
{
	report(token, EXPECTED_TOKEN, "%s", message);
	help("a model lists the signatures of its methods without the receiver: `model Shape has fn area -> float64 end end`");
	abort_compilation();
}

<*
 The model that `name` names, which `is` takes.
*>
fn Symbol* Parser.model_named(&self, Token* name)
{
	Symbol*? model = self.lookup_type(name.text);
	if (catch model) self.unknown_type(name, name.text, " after `is`");
	self.refer(name, model);
	if (model.model) return model;
	String what = model.kind == TYPE && model.is_struct ? "struct" : model.kind.label;
	report(name, MODEL_CLAIM, "`%s` is %s %s, not a model", name.text, article(what), what);
	if (model.token) note(model.token.loc, "`%s` is defined here", name.text);
	help("`is` names models, declared as `model <name> has … end`");
	abort_compilation();
}

<*
 `is <model> and <model> …` right after the name of the type `full`, or of the type `known`; the next word goes back
 otherwise.
*>
fn void Parser.read_claims(&self, String full, DataType known = NO_TYPE)
{
	Token*? first = self.next();
	if (catch first) return;
	if (first.kind != WORD || first.text != "is")
	{
		self.unread(first);
		return;
	}
	Token* after = first;
	while (true)
	{
		Token* name = self.expect(after, WORD, "model name");
		self.claims.push({ .type = full, .known = known, .model = self.model_named(name), .token = name, .space = self.here_space() });
		Token*? next = self.next();
		if (catch next) return;
		if (next.kind != WORD || next.text != "and")
		{
			self.unread(next);
			return;
		}
		after = next;
	}
}

<*
 `<type> is <model> and … end` out of the declaration of the type, at the top level; false when `token` is not
 followed by `is`.
*>
fn bool Parser.type_claims(&self, Token* token)
{
	Token*? next = self.next();
	if (catch next) return false;
	self.unread(next);
	if (next.kind != WORD || next.text != "is") return false;
	Symbol*? type = self.generic_type(token, 0, token.text) ?? self.lookup_type(token.text);
	if (catch type) self.unknown_type(token, token.text, " before `is`");
	self.refer(token, type);
	if (type.kind != TYPE) not_a_type(token, token.text, type);
	if (type.model)
	{
		report(token, MODEL_CLAIM, "`%s` is a model, which names its models in its declaration", token.text);
		help("write them after its name: `model %s is <model> has … end`", token.text);
		abort_compilation();
	}
	self.read_claims("", type.type);
	Token*? end = self.next();
	if (catch end) fail(token, EXPECTED_TOKEN, "expected `end` after the models of `%s` but found nothing", token.text);
	if (end.kind != KEYWORD || end.keyword != END) fail(end, EXPECTED_TOKEN, "expected `and` or `end` after the models of `%s` but found `%s`", token.text, end.text);
	return true;
}

<*
 Checks the `is` of the types once the program is read; true when it instantiated methods of generic types, whose
 bodies are to be read.
*>
fn bool Parser.check_claims(&self)
{
	while (self.claims.len())
	{
		Claim claim = self.claims[0];
		self.claims.remove_at(0);
		DataType type = claim.type.len ? self.symbols.get_ref(claim.type)!!.type : claim.known;
		String type_name = claim.type.len ? claim.type : type.label();
		String problem = self.unsatisfied(&self.program, type, claim.model, claim.token, false, claim.space);
		if (!problem.len)
		{
			if (claim.bound) continue;
			self.claimed.set(claim_key(type, claim.model), true);
			foreach (ancestor : claim.model.model.ancestors) self.claimed.set(claim_key(type, ancestor), true);
			continue;
		}
		if (claim.bound)
		{
			report(claim.token, MODEL_BOUND, "`%s` does not satisfy the model `%s` that `%s` of `%s` wants: %s", type_name, claim.model.name, claim.parameter, claim.generic.name.text, problem);
			note(claim.bound.loc, "the type parameter takes the types that satisfy it");
			model_help(problem, type_name);
			abort_compilation();
		}
		report(claim.token, MODEL_CLAIM, "`%s` does not satisfy the model `%s`: %s", type_name, claim.model.name, problem);
		note(claim.model.token.loc, "the model is declared here");
		model_help(problem, type_name);
		abort_compilation();
	}
	return self.next_instance();
}

fn String claim_key(DataType type, Symbol* model) => string::tformat("%s|%s", model.name, type.label());

fn void model_help(String problem, String type_name)
{
	if (problem.contains("is private to the namespace"))
	{
		help("remove `private` from the method, or write this conversion or this `is` inside its namespace");
		return;
	}
	help("declare each method of the model for the type, with a pointer to it as the receiver: `fn %s:<name> … ptr %s self as … end`", type_name, type_name);
}

<*
 Why `type` does not satisfy `model`, empty when it does. The methods of an instance of a generic type are made
 when they are missing, while the program is lowered when `lowering`; those of the bodies of the model too, unless
 `!bodies`, which also leaves out those already made.
*>
fn String Parser.unsatisfied(&self, Program* program, DataType type, Symbol* model, Token* use, bool lowering, String space, bool bodies = true)
{
	foreach (&wanted : model.model.methods)
	{
		Method* found = program.find_method(type, wanted.name);
		Symbol* owner = type.info().symbol;
		if (!found && owner && owner.origin && @ok(self.generics.get(string::tformat("%s:%s", owner.origin.full, wanted.name))))
		{
			if (lowering)
			{
				self.lower_instance(program, use, owner, wanted.name);
			}
			else
			{
				(void)self.method_instance(use, owner, wanted.name);
			}
			found = program.find_method(type, wanted.name);
		}
		if (!found && wanted.has_body && bodies)
		{
			if (lowering)
			{
				self.lower_instance(program, use, owner, wanted.name, wanted, type);
			}
			else
			{
				(void)self.default_instance(use, type, wanted);
			}
			found = program.find_method(type, wanted.name);
			if (found) found.from_body = true;
		}
		if (found && found.from_body && !bodies) found = null;
		String name = string::tformat("%s:%s", type.label(), wanted.name);
		if (!found) return string::tformat("it has no method `%s`", name);
		// As a call, a conversion out of the namespace of a private method does not see it.
		if (found.is_private && !space_contains(space, found.space)) return string::tformat("`%s` is private to the namespace `%s`", found.function.name, found.space);
		if (!found.pointer) return string::tformat("the receiver of `%s` is a `%s`, a model gives it a `ptr %s`", name, type.label(), type.label());
		Signature* has = &found.function.signature;
		Signature wanted_signature;
		if (lowering)
		{
			self.@while_lowering(program) { wanted_signature = self.model_signature(wanted, type, use); };
		}
		else
		{
			wanted_signature = self.model_signature(wanted, type, use);
		}
		Signature* wants = &wanted_signature;
		sz count = has.ins.len() - 1;
		bool same = count == wants.ins.len() && has.ins.array_view()[:count] == wants.ins.array_view() && has.in_groups.array_view()[:count] == wants.in_groups.array_view()
			&& has.outs.array_view() == wants.outs.array_view() && has.out_groups.array_view() == wants.out_groups.array_view();
		if (same) continue;
		Signature without = { .outs = has.outs };
		without.ins.tinit();
		foreach (cell : has.ins.array_view()[:count]) without.ins.push(cell);
		return string::tformat("`%s` is `%s` without its receiver, the model wants `%s`", name, function_label(&without), function_label(wants));
	}
	return "";
}

<*
 Whether `type` has a method, or its generic type, for each method of `model`: those that may satisfy it.
*>
fn bool Lowerer.may_satisfy(&self, DataType type, Symbol* model)
{
	// Only a type that says it is the model takes its bodies: the others have each method themselves.
	if (method_parser.claimed.has_key(claim_key(type, model))) return true;
	Symbol* owner = type.info().symbol;
	foreach (&wanted : model.model.methods)
	{
		Method* found = self.unit.program.find_method(type, wanted.name);
		if (found && !found.from_body) continue;
		if (owner && owner.origin && @ok(method_parser.generics.get(string::tformat("%s:%s", owner.origin.full, wanted.name)))) continue;
		return false;
	}
	return true;
}

<*
 The method `wanted` of a model for `type`, which has none of its name: its body, made the first time.
*>
fn Function* Parser.default_instance(&self, Token* use, DataType type, ModelMethod* wanted)
{
	Symbol*[] arguments = mem::talloc_array(Symbol*, 1);
	arguments[0] = self.symbol_of(type);
	return self.made_method(use, wanted.generic, arguments[0], wanted.name, arguments, wanted.space, false);
}

<*
 The address of the table of the methods of `type` for `model`, a constant of the module made the first time.
*>
fn String Lowerer.model_table(&self, DataType type, Symbol* model)
{
	Unit* unit = self.unit;
	String label = type.label();
	String key = string::tformat("%s|%s", model.name, label);
	// The function that takes the table uses its methods, whoever made it first.
	foreach (&wanted : model.model.methods) self.function.uses.push(unit.program.find_method(type, wanted.name).function);
	foreach (i, existing : unit.tables) if (existing == key)
	{
		foreach (ancestor : model.model.ancestors) self.model_table(type, ancestor);
		self.function.tables.push(i);
		return string::tformat("@model.%d", i);
	}
	sz index = unit.tables.len();
	String name = string::tformat("@model.%d", index);
	unit.tables.push(key);
	unit.table_lines.push("");
	self.function.tables.push(index);
	DString types;
	types.tinit();
	DString values;
	values.tinit();
	types.appendf("i64, ptr, %s, ptr", unit.word_type);
	values.appendf("i64 %d, ptr null, %s %d, ptr @str.%d", type_id(type), unit.word_type, label.len, unit.intern(label));
	foreach (ancestor : model.model.ancestors)
	{
		types.append(", ptr");
		values.appendf(", ptr %s", self.model_table(type, ancestor));
	}
	foreach (&wanted : model.model.methods)
	{
		types.append(", ptr");
		values.appendf(", ptr @%s", unit.symbol(unit.program.find_method(type, wanted.name).function));
	}
	unit.table_lines[index] = string::tformat("%s = private unnamed_addr constant { %s } { %s }, align 8", name, types.str_view(), values.str_view());
	return name;
}

fn void Lowerer.push_model(&self, String table, String value, Symbol* model, Token* token)
{
	self.stack.push({ PTR, 0, false, token, table, 0 });
	self.stack.push({ PTR, 0, false, token, value, 0 });
	foreach (&cell : self.stack.array_view()[self.stack.len() - 2..]) cell.group = group_of(model);
}

<*
 `@Shape` on a `ptr T`: the value of the model for the value at that address.
*>
fn void Lowerer.model_cast(&self, Op* op)
{
	Symbol* model = op.type.info().symbol;
	Cell cell = self.pop_cell(op);
	Symbol* source = cell.group ? ((DataType)(cell.group - 1)).info().symbol : null;
	if (source && source.model)
	{
		// A value of a model that is the model, or one of its ancestors, whose table its own table has.
		Cell table = self.pop_cell(op);
		long word = self.bits / 8;
		if (source == model) return self.push_model(table.ir, cell.ir, model, op.token);
		foreach (i, ancestor : source.model.ancestors)
		{
			if (ancestor != model) continue;
			return self.push_model(self.load_cell(PTR, table.ir, 8 + 3 * word + i * word, op.token).ir, cell.ir, model, op.token);
		}
		report(op.token, MODEL_CONVERSION, "a value of `%s` is not a `%s`: `%s` is not one of the models of `%s`", source.name, model.name, model.name, source.name);
		note(source.token.loc, "the model `%s` is declared here", source.name);
		help("`:as[%s]` gives it as a `%s` when its type satisfies it, in an `Option`", model.name, model.name);
		abort_compilation();
	}
	if (cell.group || !cell.type.is_typed_pointer())
	{
		report(op.token, INVALID_CAST, "`%s` takes the address of a value, a `ptr T`, but got %s `%s`", op.token.text, article(cell.type.label()), cell.group ? ((DataType)(cell.group - 1)).label() : cell.type.label());
		note(cell.token.loc, "it comes from here");
		help("push the address of the value: `addrof <name>`, the name of an `alloc` or a parameter `ptr T`");
		abort_compilation();
	}
	DataType type = cell.type.pointee();
	String problem = method_parser.unsatisfied(self.unit.program, type, model, op.token, true, op.space);
	if (problem.len)
	{
		report(op.token, MODEL_CONVERSION, "a `%s` cannot be a `%s`: %s", type.label(), model.name, problem);
		note(model.token.loc, "the model is declared here");
		model_help(problem, type.label());
		abort_compilation();
	}
	self.push_model(self.model_table(type, model), cell.ir, model, op.token);
}

<*
 `:type`, `:type_name` and the methods of the model of the value on top of the stack, called through its table;
 false for another method, one of the model type itself.
*>
fn bool Lowerer.model_call(&self, Op* op, Symbol* model)
{
	long word = self.bits / 8;
	if (op.operand)
	{
		if (op.text != "as") return false;
		// `:as[M]`: an `option::Option` of the model, found by the `typeid` of the type of the value, as for a va_list.
		Cell held = self.stack.pop()!!;
		Cell from = self.stack.pop()!!;
		Cell id = self.load_cell(int_type(64, false, self.bits), from.ir, 0, op.token);
		String found = bare_model(op.type.info().symbol) ? from.ir : self.model_lookup(id.ir, op.type.info().symbol, op.token, op.space);
		self.stack.push({ BOOL, 0, false, op.token, self.def("icmp ne ptr %s, null", found), 0 });
		self.stack.push({ PTR, 0, false, op.token, found, 0 });
		self.stack.push({ PTR, 0, false, op.token, held.ir, 0 });
		foreach (&cell : self.stack.array_view()[self.stack.len() - 3..]) cell.group = group_of(op.symbol);
		return true;
	}
	sz index = -1;
	foreach (i, &wanted : model.model.methods) if (wanted.name == op.text) index = i;
	if (index < 0 && op.text != "type" && op.text != "type_name") return false;
	Cell value = self.stack.pop()!!;
	Cell table = self.stack.pop()!!;
	if (op.text == "type")
	{
		self.stack.push(self.load_cell(int_type(64, false, self.bits), table.ir, 0, op.token));
		return true;
	}
	if (op.text == "type_name")
	{
		self.push_name(table.ir, op.token);
		return true;
	}
	ModelMethod* wanted = &model.model.methods[index];
	if (recording) mark(op.token, wanted.token, about_model_method(model, wanted), true, 1, op.text.len);
	if (wanted.uses_self)
	{
		report(op.token, MODEL_SELF, "`:%s` of the model `%s` takes or gives a `Self`, whose type a value of the model does not know", op.text, model.name);
		note(wanted.token.loc, "the method is declared here");
		help("call it on a value of the type, or in a generic function whose type parameter is the model: `fn <name>[T is %s]`", model.name);
		abort_compilation();
	}
	Cell target = self.load_cell(PTR, table.ir, 8 + 3 * word + (model.model.ancestors.len() + index) * word, op.token);
	Signature signature = { .outs = wanted.signature.outs, .out_groups = wanted.signature.out_groups };
	signature.ins.tinit();
	signature.in_groups.tinit();
	foreach (type : wanted.signature.ins) signature.ins.push(type);
	foreach (group : wanted.signature.in_groups) signature.in_groups.push(group);
	signature.ins.push(PTR);
	signature.in_groups.push(0);
	self.stack.push({ PTR, 0, false, op.token, value.ir, 0 });
	String name = string::tformat("%s:%s", model.name, op.text);
	self.emit_indirect_call(target.ir, &signature, self.pop_arguments(&signature, op.token, name), op.token);
	foreach (i, group : signature.out_groups) self.stack[self.stack.len() - signature.outs.len() + i].group = group;
	return true;
}

<*
 A model without methods nor ancestors, which every type satisfies: its table is the typeid and the name of the type.
*>
fn bool bare_model(Symbol* model) => !model.model.methods.len() && !model.model.ancestors.len();

<*
 The table of `model` for the `typeid` `id`, null when no type of the program with that id satisfies it: a switch
 on the types that do, found while the program is lowered.
*>
fn String Lowerer.model_lookup(&self, String id, Symbol* model, Token* token, String space)
{
	List{long} ids;
	ids.tinit();
	List{String} tables;
	tables.tinit();
	// shortcut: only the types of the program being compiled, not those of a library built apart, until libraries
	// export their tables.
	// Lowering the methods of a generic type can make new types.
	for (uint i = 0; i < type_count; i++)
	{
		DataType type = (DataType)i;
		if (type == NO_TYPE || type == STRING || type.info().symbol == model || !self.may_satisfy(type, model)) continue;
		if (method_parser.unsatisfied(self.unit.program, type, model, token, true, space, method_parser.claimed.has_key(claim_key(type, model))).len) continue;
		long found = type_id(type);
		bool seen;
		foreach (other : ids) if (other == found) seen = true;
		if (seen) continue;
		ids.push(found);
		tables.push(self.model_table(type, model));
	}
	long check = self.checks++;
	DString cases;
	cases.tinit();
	foreach (k, found : ids) cases.appendf(" i64 %d, label %%M%d.%d", found, check, k);
	self.ins("switch i64 %s, label %%M%d.n [%s ]", id, check, cases.str_view());
	DString incoming;
	incoming.tinit();
	foreach (k, table : tables)
	{
		self.body.appendf("M%d.%d:\n", check, k);
		self.ins("br label %%M%d.j", check);
		incoming.appendf("[ %s, %%M%d.%d ], ", table, check, k);
	}
	self.body.appendf("M%d.n:\n", check);
	self.ins("br label %%M%d.j", check);
	self.body.appendf("M%d.j:\n", check);
	return self.def("phi ptr %s[ null, %%M%d.n ]", incoming.str_view(), check);
}

<*
 The `std::option::Option` of the model that `:as[<model>]` gives, made the first time.
*>
fn Symbol* Parser.model_option(&self, Token* token, Symbol* model)
{
	if (!model.model) bad_va_method(token, string::tformat("`:as` takes a model between brackets, `%s` is not one", model.name));
	Generic*? option = self.generics.get("std::option::Option");
	if (catch option)
	{
		report(token, UNKNOWN_TYPE, "`:as` gives a `std::option::Option`, which is not declared");
		help("write `addin \"std/option\"`");
		abort_compilation();
	}
	String name = string::tformat("std::option::Option[%s]", spelled(model.type));
	if (catch self.symbols.get_ref(name))
	{
		Symbol*[] arguments = mem::talloc_array(Symbol*, 1);
		arguments[0] = model;
		self.instantiate_type(token, option, name, arguments);
	}
	return self.symbols.get_ref(name)!!;
}
