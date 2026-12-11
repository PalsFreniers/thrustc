module thrust;

<*
 `test "<name>" … end`: a function without parameters nor results, in a file of `tests/`, which
 `thrust test` runs in a process of its own.
*>
fn void Parser.test_block(&self, Token* keyword)
{
	if (!self.options.tests.len || !canonical_path(keyword.loc.file).starts_with(string::tformat("%s/", self.options.tests)))
	{
		self.misplaced(keyword, "`test` is only allowed in the files of the `tests` directory of a project", "move the test to a file of `tests/`, which `thrust test` builds and runs");
	}
	Pending pending = self.take_pending();
	self.reject_pragmas(&pending, keyword, true, true);
	Token* name = self.expect(keyword, STR, "name of the test");
	foreach (other : self.program.tests)
	{
		if (other.token.str != name.str) continue;
		report(name, DUPLICATE_NAME, "the test \"%s\" is declared twice", name.str);
		note(other.token.loc, "first declared here");
		help("give each test its own name");
		abort_compilation();
	}
	// It has no name to call: the runner calls it by the name the compiler gives it.
	Token* hidden = mem::tnew(Token, *name);
	hidden.kind = WORD;
	hidden.text = string::tformat("__test_%d", self.program.tests.len());
	Function* function = self.open_function(keyword, hidden, &pending);
	function.token = name;
	function.test = true;
	self.program.functions.push(function);
	self.program.tests.push(function);
	self.declare(function.name, { .kind = FUNCTION, .token = name, .function = function, .text = string::tformat("test \"%s\"", name.str) });
	self.current = function;
}

<*
 `assert "<message>" <condition> end`, in a `test` block: the condition leaves a `bool`, and the test
 fails with the message when it is false.
*>
fn void Parser.assertion(&self, Token* keyword)
{
	if (!self.current || !self.current.test) self.misplaced(keyword, "`assert` is only allowed in a `test` block", "check the value in a `test` block of a file of `tests/`, or with `static_assert` at compile time");
	Token* message = self.expect(keyword, STR, "assertion message");
	self.open(keyword, ASSERT_OPEN);
	self.program.ops[self.here() - 1].text = message.str;
}

<*
 The entry of the tests of a file: it runs the test whose number is its first argument.
*>
fn void Parser.test_runner(&self)
{
	// Once: after an error in it, the parse goes on from the next declaration.
	self.tested = true;
	DString text;
	text.tinit();
	text.append("addin \"std/testing\"\nfn __tests -> int as\n  std::testing::index\n");
	foreach (i, test : self.program.tests)
	{
		text.appendf("  dup %d = if go _ %s 0 ret end\n", i, test.name);
		if (self.options.test_names) self.options.test_names.push(test.token.str);
	}
	text.append("  _ 1\nend\n");
	self.push_file("<tests>", text.str_view());
	while (try token = self.next()) self.parse(token);
}

<*
 The end of an `assert`: its block left one `bool` above the stack it started from.
*>
fn void Lowerer.assertion(&self, Op* op)
{
	sz height = self.asserts.pop()!!;
	Token* keyword = self.unit.program.ops[op.operand].token;
	if (self.stack.len() != height + 1 || self.stack[height].type != BOOL)
	{
		long left = (long)self.stack.len() - (long)height;
		String what = left < 0 ? string::tformat("takes %d value%s from below it", -left, left == -1 ? "" : "s") : left == 1 ? string::tformat("leaves %s `%s`", article(self.stack[height].type.label()), self.stack[height].type.label()) : string::tformat("leaves %d values", left);
		report(keyword, ASSERT_RESULT, "the block of `assert` must leave one `bool`, but it %s", what);
		note(op.token.loc, "the block ends here");
		help("compare the values to get a `bool`, for example `a b =`");
		abort_compilation();
	}
	Cell top = self.stack.pop()!!;
	Function* stop = self.unit.program.find("std::testing::fail");
	if (!stop) fail(op.token, ASSERT_RESULT, "`assert` needs the function `std::testing::fail` of `addin \"std/testing\"`");
	long check = self.checks++;
	self.ins("br i1 %s, label %%C%d, label %%X%d", top.ir, check, check);
	self.body.appendf("X%d:\n", check);
	Cell[4] text;
	String place = string::tformat("%s:%d:%d", keyword.loc.file, keyword.loc.line, keyword.loc.col);
	foreach (i, part : (String[2]){ place, op.text })
	{
		text[2 * i] = known_cell(UINT, part.len, op.token, self.bits);
		text[2 * i + 1] = { pointer_to(UINT8), 0, false, op.token, string::tformat("@str.%d", self.unit.intern(part)), 0 };
	}
	self.emit_call(stop, &text, op.token);
	self.body.appendf("  unreachable\nC%d:\n", check);
}
