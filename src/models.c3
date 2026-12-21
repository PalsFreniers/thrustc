module thrust;
import std::collections;

<*
 A model lists methods: a type that has all of them, each with the same signature and a pointer to the type as
 its receiver, satisfies it, whether it says so with `is` or not. A value of a model is a struct of two cells: the
 address of the table of the methods of the type of the value, then the address of the value. A table is the
 `typeid` of the type (8 bytes), its name as a `str`, then the addresses of the methods in the order of the model.
*>
struct Model
{
	List{ModelMethod} methods;
}

struct ModelMethod
{
	String    name;
	Token*    token;
	Signature signature; // Without the receiver.
}

// `is <model>` after the name of a type, checked once the program is read.
struct Claim
{
	String  type;
	Symbol* model;
	Token*  token;
}

// What a value of a model knows without its methods.
const String[] MODEL_BUILT_IN = { "type", "type_name" };

<*
 `model <name> has fn <method> <parameters> -> <results> end … end`.
*>
fn void Parser.model(&self, Token* keyword)
{
	self.top_level(keyword);
	Token* name = self.expect(keyword, WORD, "model name");
	self.check_new(name);
	Token*? has = self.next();
	if (catch has) bad_model(name, "expected `has` after the name of the model but found nothing");
	if (has.kind != WORD || has.text != "has") bad_model(has, string::tformat("expected `has` after the name of the model but found `%s`", has.text));
	long word = self.bits / 8;
	Model* model = mem::tnew(Model);
	Symbol* type = self.declare(self.qualified(name.text), { .kind = TYPE, .token = name, .is_struct = true, .size = 2 * word, .align = word, .model = model, .text = string::tformat("model %s", name.text) });
	type.type = structure_of(type);
	type.members.push({ "table", PTR, 0 });
	type.members.push({ "value", PTR, word });
	type.fields.push({ "table", PTR, 0, name });
	type.fields.push({ "value", PTR, word, name });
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
		List{Param} params;
		params.tinit();
		model.methods.push({ method.text, method, self.signature(END, &params, method) });
	}
}

fn void bad_model(Token* token, String message) @noreturn
{
	report(token, EXPECTED_TOKEN, "%s", message);
	help("a model lists the signatures of its methods without the receiver: `model Shape has fn area -> float64 end end`");
	abort_compilation();
}

<*
 `is <model> and <model> …` right after the name of the type `full`; the next word goes back otherwise.
*>
fn void Parser.read_claims(&self, String full)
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
		Symbol*? model = self.lookup_type(name.text);
		if (catch model) self.unknown_type(name, name.text, " after `is`");
		self.refer(name, model);
		if (!model.model)
		{
			String what = model.kind == TYPE && model.is_struct ? "struct" : model.kind.label;
			report(name, MODEL_CLAIM, "`%s` is %s %s, not a model", name.text, article(what), what);
			if (model.token) note(model.token.loc, "`%s` is defined here", name.text);
			help("`is` names models, declared as `model <name> has … end`");
			abort_compilation();
		}
		self.claims.push({ full, model, name });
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
 Checks the `is` of the types once the program is read; true when it instantiated methods of generic types, whose
 bodies are to be read.
*>
fn bool Parser.check_claims(&self)
{
	while (self.claims.len())
	{
		Claim claim = self.claims[0];
		self.claims.remove_at(0);
		Symbol* type = self.symbols.get_ref(claim.type)!!;
		String problem = self.unsatisfied(&self.program, type.type, claim.model, claim.token, false);
		if (!problem.len) continue;
		report(claim.token, MODEL_CLAIM, "`%s` does not satisfy the model `%s`: %s", type.name, claim.model.name, problem);
		note(claim.model.token.loc, "the model is declared here");
		help("declare each method of the model for the type, with a pointer to it as the receiver: `fn %s:<name> … ptr %s self as … end`", type.name, type.name);
		abort_compilation();
	}
	return self.next_instance();
}

<*
 Why `type` does not satisfy `model`, empty when it does. The methods of an instance of a generic type are made
 when they are missing, while the program is lowered when `lowering`.
*>
fn String Parser.unsatisfied(&self, Program* program, DataType type, Symbol* model, Token* use, bool lowering)
{
	// shortcut: a private method satisfies a model everywhere, until the models have rules of their own for it.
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
		String name = string::tformat("%s:%s", type.label(), wanted.name);
		if (!found) return string::tformat("it has no method `%s`", name);
		if (!found.pointer) return string::tformat("the receiver of `%s` is a `%s`, a model gives it a `ptr %s`", name, type.label(), type.label());
		Signature* has = &found.function.signature;
		Signature* wants = &wanted.signature;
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
	Symbol* owner = type.info().symbol;
	foreach (&wanted : model.model.methods)
	{
		if (self.unit.program.find_method(type, wanted.name)) continue;
		if (owner && owner.origin && @ok(method_parser.generics.get(string::tformat("%s:%s", owner.origin.full, wanted.name)))) continue;
		return false;
	}
	return true;
}

<*
 The address of the table of the methods of `type` for `model`, a constant of the module made the first time.
*>
fn String Lowerer.model_table(&self, DataType type, Symbol* model)
{
	Unit* unit = self.unit;
	String label = type.label();
	String key = string::tformat("%s|%s", model.name, label);
	foreach (i, existing : unit.tables) if (existing == key) return string::tformat("@model.%d", i);
	String name = string::tformat("@model.%d", unit.tables.len());
	unit.tables.push(key);
	DString types;
	types.tinit();
	DString values;
	values.tinit();
	types.appendf("i64, %s, ptr", unit.word_type);
	values.appendf("i64 %d, %s %d, ptr @str.%d", type_id(type), unit.word_type, label.len, unit.intern(label));
	foreach (&wanted : model.model.methods)
	{
		types.append(", ptr");
		values.appendf(", ptr @%s", unit.symbol(unit.program.find_method(type, wanted.name).function));
	}
	unit.declare(string::tformat("%s = private unnamed_addr constant { %s } { %s }, align 8", name, types.str_view(), values.str_view()));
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
	if (cell.group || !cell.type.is_typed_pointer())
	{
		report(op.token, INVALID_CAST, "`%s` takes the address of a value, a `ptr T`, but got %s `%s`", op.token.text, article(cell.type.label()), cell.group ? ((DataType)(cell.group - 1)).label() : cell.type.label());
		note(cell.token.loc, "it comes from here");
		help("push the address of the value: `addrof <name>`, the name of an `alloc` or a parameter `ptr T`");
		abort_compilation();
	}
	DataType type = cell.type.pointee();
	String problem = method_parser.unsatisfied(self.unit.program, type, model, op.token, true);
	if (problem.len)
	{
		report(op.token, MODEL_CONVERSION, "a `%s` cannot be a `%s`: %s", type.label(), model.name, problem);
		note(model.token.loc, "the model is declared here");
		help("declare each method of the model for the type, with a pointer to it as the receiver: `fn %s:<name> … ptr %s self as … end`", type.label(), type.label());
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
	if (op.operand) return false;
	long word = self.bits / 8;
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
		self.push_name(table.ir, op.token, 8);
		return true;
	}
	ModelMethod* wanted = &model.model.methods[index];
	Cell target = self.load_cell(PTR, table.ir, 8 + 2 * word + index * word, op.token);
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
 The table of `model` for the `typeid` `id`, null when no type of the program with that id satisfies it: a switch
 on the types that do, found while the program is lowered.
*>
fn String Lowerer.model_lookup(&self, String id, Symbol* model, Token* token)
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
		if (method_parser.unsatisfied(self.unit.program, type, model, token, true).len) continue;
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
