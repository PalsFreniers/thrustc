module thrust;

<*
 `try` and `unwrap` take the `std::option::Option[T]` or the `std::result::Result[T,E]` of `lib/std/option` on top of
 the stack: a struct of a `bool`, the value and, for a `Result`, the error.
*>
fn bool is_wrapper(Symbol* type) => type.origin && (type.origin.full == "std::option::Option" || type.origin.full == "std::result::Result");

fn bool is_result(Symbol* type) => type.origin.full == "std::result::Result";

// The member `name` of a struct.
fn Cell member_value(Cell value, String name)
{
	sz first;
	foreach (field : value.type.info().symbol.fields)
	{
		if (field.name == name) return value_at(value.parts, first, field.type, value.token);
		first += cells_of(field.type).len;
	}
	unreachable();
}

fn Symbol* Lowerer.wrapped(&self, Op* op)
{
	if (!self.stack.len()) missing_values(op.token, "`%s` takes an `Option` or a `Result` on top of the stack, but the stack is empty", op.token.text);
	Cell top = self.stack[self.stack.len() - 1];
	DataType type = top.type;
	if (type.is_struct() && is_wrapper(type.info().symbol)) return type.info().symbol;
	report(op.token, NOT_AN_OPTION, "`%s` takes a `std::option::Option` or a `std::result::Result` but the top of the stack is %s `%s`", op.token.text, article(type.label()), type.label());
	note(top.token.loc, "it comes from here");
	help("make one with `std::option::some[T]`, `std::option::none[T]`, `std::result::ok[T,E]` or `std::result::err[T,E]`, from `addin \"std/option\"`");
	abort_compilation();
}

// The `bool` of the value on top of the stack, true when it holds a value.
fn Cell Lowerer.present(&self) => self.stack[self.stack.len() - 1].parts[0];

<*
 `try`, first: pushes whether the value is a failure, for the `go` that returns it.
*>
fn void Lowerer.try_check(&self, Op* op)
{
	Symbol* type = self.wrapped(op);
	Signature* signature = &self.function.signature;
	Symbol* output = signature.outs.len() == 1 && signature.outs[0].is_struct() ? signature.outs[0].info().symbol : null;
	bool fits = output && output.origin == type.origin;
	if (fits && is_result(type)) fits = output.arguments[1].type == type.arguments[1].type;
	if (!fits)
	{
		String kind = is_result(type) ? string::tformat("a `std::result::Result[…,%s]`", type.arguments[1].name) : "a `std::option::Option[…]`";
		String returned = output ? string::tformat("`%s`", output.name) : code_or_nothing(describe_types(&signature.outs));
		report(op.token, TRY_RESULT, "`try` on %s `%s` returns its failure, but function `%s` returns %s", article(type.name), type.name, self.function.name, returned);
		note(self.function.token.loc, "the function is declared here");
		help("`try` needs a function that returns only %s; elsewhere, test the value with `:is_%s` or stop on a failure with `unwrap`", kind, is_result(type) ? "ok" : "some");
		abort_compilation();
	}
	Cell present = self.present();
	Cell failed = present.known ? known_cell(BOOL, present.value ? 0 : 1, op.token, self.bits) : { BOOL, 0, false, op.token, self.def("xor i1 %s, true", present.ir), {} };
	self.stack.push(failed);
}

<*
 `try`, on a failure, after the deferred code: returns a `none`, or an `err` with the same error.
*>
fn void Lowerer.try_return(&self, Op* op)
{
	self.check_returns(op.token);
	Symbol* type = self.wrapped(op);
	DataType output = self.function.signature.outs[0];
	Cell[] error;
	if (is_result(type)) error = member_value(self.stack[self.stack.len() - 1], "error").leaves();
	Member[] members = cells_of(output);
	Cell[] parts = mem::talloc_array(Cell, members.len);
	foreach (i, member : members) parts[i] = known_cell(member.type, 0, op.token, self.bits);
	parts[members.len - error.len..] = error[..];
	self.stack.clear();
	self.stack.push(struct_cell(output, parts, op.token));
	self.return_values(op);
}

<*
 Replaces the `Option` or `Result` on top of the stack by its value.
*>
fn void Lowerer.unwrapped(&self) => self.stack.push(member_value(self.stack.pop()!!, "value"));

fn void Lowerer.try_value(&self, Op* op)
{
	(void)self.wrapped(op);
	self.unwrapped();
}

<*
 `unwrap`: the value, or the program stops with the place of `unwrap` on the standard error.
*>
fn void Lowerer.unwrap(&self, Op* op)
{
	Symbol* type = self.wrapped(op);
	Cell present = self.present();
	if (!present.known || !present.value)
	{
		Function* stop = null;
		foreach (function : self.unit.program.functions) if (function.name == "std::option::fail") stop = function;
		if (!stop) fail(op.token, NOT_AN_OPTION, "`unwrap` needs the function `std::option::fail` of `addin \"std/option\"`");
		long check = self.checks++;
		self.ins("br i1 %s, label %%C%d, label %%X%d", present.ir, check, check);
		self.body.appendf("X%d:\n", check);
		String place = place_of(op.token);
		String message = is_result(type) ? "unwrap on an err" : "unwrap on a none";
		Cell[2] text = { self.text_cell(place, op.token), self.text_cell(message, op.token) };
		self.emit_call(stop, &text, op.token);
		self.body.appendf("  unreachable\nC%d:\n", check);
	}
	self.unwrapped();
}
