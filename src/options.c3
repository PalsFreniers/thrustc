module thrust;

<*
 `try` and `unwrap` take the `std::option::Option[T]` or the `std::result::Result[T,E]` of `lib/std/option` on top of
 the stack: a struct of a `bool`, the value and, for a `Result`, the error.
*>
fn bool is_wrapper(Symbol* type) => type.origin && (type.origin.full == "std::option::Option" || type.origin.full == "std::result::Result");

fn bool is_result(Symbol* type) => type.origin.full == "std::result::Result";

// The cells of the member `name` of `type`, which are in a row.
fn long member_cells(Symbol* type, String name)
{
	long count;
	foreach (member : type.members) if (member.name == name || (member.name.starts_with(name) && member.name[name.len..].starts_with("."))) count++;
	return count;
}

fn Symbol* Lowerer.wrapped(&self, Op* op)
{
	if (!self.stack.len()) missing_values(op.token, "`%s` takes an `Option` or a `Result` on top of the stack, but the stack is empty", op.token.text);
	Cell top = self.stack[self.stack.len() - 1];
	DataType type = top.group ? (DataType)(top.group - 1) : top.type;
	if (top.group && is_wrapper(type.info().symbol)) return type.info().symbol;
	report(op.token, NOT_AN_OPTION, "`%s` takes a `std::option::Option` or a `std::result::Result` but the top of the stack is %s `%s`", op.token.text, article(type.label()), type.label());
	note(top.token.loc, "it comes from here");
	help("make one with `std::option::some[T]`, `std::option::none[T]`, `std::result::ok[T,E]` or `std::result::err[T,E]`, from `addin \"std/option\"`");
	abort_compilation();
}

// The `bool` of the value on top of the stack, true when it holds a value.
fn Cell Lowerer.present(&self, Symbol* type) => self.stack[self.stack.len() - type.members.len()];

<*
 `try`, first: pushes whether the value is a failure, for the `go` that returns it.
*>
fn void Lowerer.try_check(&self, Op* op)
{
	Symbol* type = self.wrapped(op);
	Signature* signature = &self.function.signature;
	Symbol* output = signature.out_groups.len() && signature.out_groups[0] ? ((DataType)(signature.out_groups[0] - 1)).info().symbol : null;
	bool fits = output && output.origin == type.origin && output.members.len() == signature.outs.len();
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
	Cell present = self.present(type);
	Cell failed = present.known ? known_cell(BOOL, present.value ? 0 : 1, op.token, self.bits) : { BOOL, 0, false, op.token, self.def("xor i1 %s, true", present.ir), 0 };
	self.stack.push(failed);
}

<*
 `try`, on a failure, after the deferred code: returns a `none`, or an `err` with the same error.
*>
fn void Lowerer.try_return(&self, Op* op)
{
	Symbol* type = self.wrapped(op);
	Signature* signature = &self.function.signature;
	Symbol* output = ((DataType)(signature.out_groups[0] - 1)).info().symbol;
	long errors = is_result(type) ? member_cells(type, "error") : 0;
	Cell[] error = mem::talloc_array(Cell, errors);
	for (long i = 0; i < errors; i++) error[i] = self.stack[self.stack.len() - errors + i];
	self.stack.clear();
	foreach (i, member : output.members)
	{
		Cell cell = known_cell(member.type, 0, op.token, self.bits);
		if (i >= output.members.len() - errors) cell = error[i - (output.members.len() - errors)];
		cell.group = signature.out_groups[i];
		self.stack.push(cell);
	}
	self.return_values(op);
}

<*
 Replaces the `Option` or `Result` on top of the stack by its value.
*>
fn void Lowerer.unwrapped(&self, Op* op, Symbol* type)
{
	long values = member_cells(type, "value");
	long cells = type.members.len();
	Cell[] value = mem::talloc_array(Cell, values);
	for (long i = 0; i < values; i++) value[i] = self.stack[self.stack.len() - cells + 1 + i];
	for (long i = 0; i < cells; i++) (void)self.stack.pop();
	uint group = group_of(type.arguments[0]);
	foreach (cell : value)
	{
		cell.group = group;
		self.stack.push(cell);
	}
}

fn void Lowerer.try_value(&self, Op* op) => self.unwrapped(op, self.wrapped(op));

<*
 `unwrap`: the value, or the program stops with the place of `unwrap` on the standard error.
*>
fn void Lowerer.unwrap(&self, Op* op)
{
	Symbol* type = self.wrapped(op);
	Cell present = self.present(type);
	if (!present.known || !present.value)
	{
		Function* stop = null;
		foreach (function : self.unit.program.functions) if (function.name == "std::option::fail") stop = function;
		if (!stop) fail(op.token, NOT_AN_OPTION, "`unwrap` needs the function `std::option::fail` of `addin \"std/option\"`");
		long check = self.checks++;
		self.ins("br i1 %s, label %%C%d, label %%X%d", present.ir, check, check);
		self.body.appendf("X%d:\n", check);
		Cell[4] text;
		String place = string::tformat("%s:%d:%d", op.token.loc.file, op.token.loc.line, op.token.loc.col);
		String message = is_result(type) ? "unwrap on an err" : "unwrap on a none";
		foreach (i, part : (String[2]){ place, message })
		{
			text[2 * i] = known_cell(UINT, part.len, op.token, self.bits);
			text[2 * i + 1] = { pointer_to(UINT8), 0, false, op.token, string::tformat("@str.%d", self.unit.intern(part)), 0 };
		}
		self.emit_call(stop, &text, op.token);
		self.body.appendf("  unreachable\nC%d:\n", check);
	}
	self.unwrapped(op, type);
}
