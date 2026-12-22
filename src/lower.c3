module thrust;
import std::collections, std::os, std::math;

alias TypeList = List{DataType};

macro clone(list)
{
	$Typeof(*list) copy;
	copy.add_all(list);
	return copy;
}

fn bool same_types(Stack* a, Stack* b)
{
	if (a.len() != b.len()) return false;
	foreach (i, cell : *a) if (cell.type != (*b)[i].type) return false;
	return true;
}

fn bool stack_converts(Stack* stack, TypeList* types, int word)
{
	if (stack.len() != types.len()) return false;
	foreach (i, cell : *stack) if (!convertible(cell, (*types)[i], word)) return false;
	return true;
}

fn String with_nul(String text)
{
	DString out;
	out.init(tmem);
	out.append(text);
	out.append_char(0);
	return out.str_view();
}

fn String lower_function(Unit* unit, Function* function)
{
	Lowerer lowerer = { .unit = unit, .function = function, .bits = unit.target.bits, .word_type = unit.word_type };
	lowerer.body.init(tmem);
	lowerer.states.init(tmem);
	lowerer.bindings.init(tmem);
	lowerer.spills.init(tmem);
	lowerer.slot_set.init(tmem);
	sz file = unit.file_node(function.token.loc.file);
	sz type = unit.node("!DISubroutineType(types: !{null})");
	lowerer.scope_file = file;
	lowerer.scope = unit.node(string::tformat(
		"distinct !DISubprogram(name: \"%s\", scope: !%d, file: !%d, line: %d, type: !%d, scopeLine: %d, spFlags: DISPFlagDefinition, unit: !0)",
		function.name, file, file, function.token.loc.line, type, function.token.loc.line));
	lowerer.frame = unit.program.ops[function.addr].operand;
	DataType[] types = leaf_types(function.signature.ins.array_view());
	Cell[] leaves = mem::talloc_array(Cell, types.len);
	foreach (i, leaf : types) leaves[i] = { leaf, 0, false, function.token, string::tformat("%%p%d", i), {} };
	sz first;
	foreach (parameter : function.signature.ins)
	{
		lowerer.stack.push(value_at(leaves, first, parameter, function.token));
		first += cells_of(parameter).len;
	}
	lowerer.reachable = true;
	lowerer.run();
	return lowerer.assemble();
}

fn void Lowerer.at(&self, Token* token)
{
	self.location = string::tformat(", !dbg !%d", self.unit.location_node(token, self.scope, self.scope_file));
}

fn String Lowerer.slot(&self, sz depth, DataType type)
{
	String name = string::tformat("%%s%d.%s", depth, self.ir_type(type));
	if (!self.slot_set.has_key(name))
	{
		self.slot_set.set(name, true);
		self.slots.push(string::tformat("  %s = alloca %s\n", name, self.ir_type(type)));
	}
	return name;
}

fn void Lowerer.spill(&self)
{
	foreach (depth, cell : leaves_of(self.stack.array_view())) self.ins("store %s %s, ptr %s", self.ir_type(cell.type), cell.ir, self.slot(depth, cell.type));
}

fn void Lowerer.reload(&self)
{
	sz depth;
	foreach (&cell : self.stack)
	{
		// New leaves: the values that the others share stay as they are.
		Cell[] leaves = mem::talloc_array(Cell, cell.leaves().len);
		foreach (i, leaf : cell.leaves())
		{
			leaf.ir = self.def("load %s, ptr %s", self.ir_type(leaf.type), self.slot(depth, leaf.type));
			leaf.known = false;
			leaves[i] = leaf;
			depth++;
		}
		*cell = value_at(leaves, 0, cell.type, cell.token);
	}
}

fn void Lowerer.record_edge(&self, sz target, Token* token, bool back)
{
	if (try known = self.states.get_ref(target))
	{
		if (same_types(known, &self.stack)) return;
		Token* join = self.unit.program.ops[target].token;
		if (back)
		{
			report(token, LOOP_STACK, "loops are not allowed to alter the types and amount of elements on the stack");
			note(join.loc, "at the start of the loop: %s", or_nothing(describe_stack(known)));
			note(token.loc, "after one iteration: %s", or_nothing(describe_stack(&self.stack)));
			help("an iteration must leave the stack as it found it: drop or store the values that it pushes");
		}
		else
		{
			report(join, BRANCH_STACK, "the stack differs between the branches that join here");
			note(join.loc, "on the other path: %s", or_nothing(describe_stack(known)));
			note(token.loc, "on this path: %s", or_nothing(describe_stack(&self.stack)));
			help("every branch must leave the same types on the stack, and an `if` without `else` must leave it unchanged");
		}
		abort_compilation();
	}
	self.states.set(target, clone(&self.stack));
}

fn void Lowerer.branch(&self, sz target, Token* token, bool back)
{
	self.record_edge(target, token, back);
	self.spill();
	self.ins("br label %%L%d", target);
}

fn void Lowerer.enter_label(&self, sz ip, Op* op)
{
	if (self.reachable)
	{
		self.branch(ip, op.token, false);
	}
	else if (try pending = self.states.get_ref(ip))
	{
		self.stack = clone(pending);
		self.reachable = true;
	}
	else
	{
		return;
	}
	self.body.appendf("L%d:\n", ip);
	self.reload();
	if (op.kind == WHILE) self.states.set(ip, clone(&self.stack));
}

fn void Lowerer.run(&self)
{
	Program* program = self.unit.program;
	deferring = 0;
	HashMap{sz, bool} targets;
	targets.init(tmem);
	for (sz ip = self.function.addr + 1; ip <= self.function.last; ip++)
	{
		Op* op = &program.ops[ip];
		switch (op.kind)
		{
			case DO: case ELIF: case ELSE: targets.set(op.operand, true);
			case END: if (op.operand != ip + 1) targets.set(op.operand, true);
			default: break;
		}
	}
	for (sz ip = self.function.addr + 1; ip <= self.function.last; ip++)
	{
		Op* op = &program.ops[ip];
		self.at(op.token);
		if (op.kind == WHILE || targets.has_key(ip)) self.enter_label(ip, op);
		if (self.reachable) self.lower_op(ip, op);
	}
}

fn void Lowerer.lower_op(&self, sz ip, Op* op)
{
	Stack* stack = &self.stack;
	switch (op.kind)
	{
		case PUSH:
			stack.push(known_cell(op.type, op.operand, op.token, self.bits));
		case PUSH_STR:
			stack.push(self.text_cell(op.text, op.token));
		case PUSH_CSTR:
			stack.push({ pointer_to(UINT8), 0, false, op.token, string::tformat("@str.%d", self.unit.intern(with_nul(op.text))), {} });
		case PUSH_MEM:
			String base = op.text.len ? string::tformat("@%s", op.text) : "@mem";
			String address = op.operand == 0 ? base : string::tformat("getelementptr (i8, ptr %s, i64 %d)", base, op.operand);
			stack.push({ op.type, 0, false, op.token, address, {} });
		case PUSH_LOCAL:
			stack.push({ op.type, 0, false, op.token, self.address("%frame", op.operand), {} });
		case BIND:          self.bind(op);
		case SPILL:         self.spill_parameter(op);
		case SPILL_ADDR:    self.spill_address(op);
		case EXPECT:        self.expect_pointer(op);
		case PACK:          self.pack_bindings(op);
		case RESTORE:       self.restore();
		case SLICE:         self.slice(op);
		case RANGE:         self.range(op);
		case VIEW:          self.view(op);
		case AT_OPEN:       op.depth = stack.len();
		case INDEX:         self.index(op);
		case PUSH_FN:
			self.function.uses.push(op.function);
			stack.push({ op.type, 0, false, op.token, string::tformat("@%s", self.unit.symbol(op.function)), {} });
		case FUNCALL:       self.funcall(op);
		case MEMBER: case MEMBER_ADDR: self.member(op);
		case CAST:
			if (op.type.has_fields()) return self.make(op);
			apply(stack, CAST, op.token, self.bits, self, op.type);
		case FLATOUT:       self.flatout(op);
		case PUSH_BINDING:  self.push_binding(op);
		case TYPEIS:        self.type_is(op);
		case STATIC_ASSERT: self.static_assert(op);
		case INTRINSIC:     if (!self.call_operator(op)) apply(stack, op.intrinsic, op.token, self.bits, self);
		case CALL:          self.call(op);
		case DO:            self.go(ip, op);
		case ELIF: case ELSE:
			self.jump(ip, op);
		case END:
			if (op.operand != ip + 1) self.jump(ip, op);
		case RETURN:        self.return_values(op);
		case DEFER:
			// The deferred code starts from an empty stack, the values below it are not its own.
			self.hidden.push(clone(stack));
			stack.clear();
			deferring++;
		case DEFER_END:     self.end_defer(op);
		case METHOD:        self.call_method(op);
		case TRY_CHECK:     self.try_check(op);
		case TRY_RETURN:    self.try_return(op);
		case TRY_VALUE:     self.try_value(op);
		case UNWRAP:        self.unwrap(op);
		case ASSERT_OPEN:   self.asserts.push(stack.len());
		case ASSERT_CHECK:  self.assertion(op);
		case ASM:           self.inline_asm(op);
		case VA_OPEN:       self.va_heights.push(stack.len());
		case VA_CLOSE:      self.va_close(op);
		case VA_REBIND:     self.va_rebind(op);
		case MODEL_CAST:    self.model_cast(op);
		default:            break;
	}
}

fn void Lowerer.jump(&self, sz ip, Op* op)
{
	self.branch(op.operand, op.token, op.operand <= ip);
	self.reachable = false;
}

fn void Lowerer.go(&self, sz ip, Op* op)
{
	Cell? popped = self.stack.pop();
	if (catch popped) fail(op.token, GO_CONDITION, "`go` needs a `bool` condition on the stack, but the stack is empty");
	Cell condition = popped;
	if (condition.type != BOOL)
	{
		report(op.token, GO_CONDITION, "the condition of `go` must be a `bool` but it is %s `%s`", article(condition.type.label()), condition.type.label());
		help("compare the value to get a `bool`, for example `0 !=`");
		abort_compilation();
	}
	if (condition.known)
	{
		if (condition.value == 0) self.jump(ip, op);
		return;
	}
	self.record_edge(op.operand, op.token, false);
	self.spill();
	self.ins("br i1 %s, label %%T%d, label %%L%d", condition.ir, ip, op.operand);
	self.body.appendf("T%d:\n", ip);
}

fn void Lowerer.bind(&self, Op* op)
{
	Stack* stack = &self.stack;
	if (stack.len() <= op.depth) missing_values(op.token, "not enough arguments for the `%s` keyword", op.token.text);
	Cell cell = (*stack)[stack.len() - op.depth - 1];
	if (op.symbol)
	{
		DataType type = op.symbol.type;
		if (!convertible(cell, type, self.bits))
		{
			report(op.token, BINDING_TYPE, "cannot bind %s `%s` as %s `%s`", article(cell.type.label()), cell.type.label(), article(type.label()), type.label());
			note(cell.token.loc, "the `%s` comes from here", cell.type.label());
			help("cast the value first, or bind it as `any` to keep its type");
			abort_compilation();
		}
		cell = cast_cell(self, cell, type, self.bits);
	}
	foreach (i, leaf : cell.leaves())
	{
		self.declare_value(cell.type.is_struct() ? string::tformat("%s.%s", op.text, cell.type.info().symbol.members[i].name) : op.text, leaf, op.token);
	}
	self.bindings.set(op.operand, cell);
}

fn void Lowerer.expect_pointer(&self, Op* op)
{
	Cell? popped = self.stack.pop();
	if (catch popped) missing_values(op.token, "not enough arguments for `%s`", op.token.text);
	Cell cell = popped;
	if (!cell.type.is_pointer() || (cell.type != op.type && cell.type != PTR))
	{
		report(op.token, POINTER_EXPECTED, "`%s` needs a `%s` but got `%s`", op.token.text, op.type.label(), cell.type.label());
		help("cast the address with `%s` if it points to this type", cast_syntax(op.type));
		abort_compilation();
	}
	cell.type = op.type;
	self.stack.push(cell);
}

<*
 A parameter is copied to the frame when its address is taken, or when its type has a `.` operator:
 the copy is made through that operator, which is only known once the whole program is parsed.
*>
fn void Lowerer.spill_parameter(&self, Op* op)
{
	if (!op.symbol) return self.spill_any(op);
	DataType pointer = pointer_to(op.symbol.type);
	long offset = op.operand;
	Function* custom = self.accessor(STORE_T, pointer, op.token);
	bool inside = custom && custom == self.function;
	if (offset == NO_ADDR)
	{
		if (!custom || inside || op.depth) return;
		self.frame = align_up(self.frame, math::min(op.symbol.align, MEMORY_ALIGNMENT));
		offset = self.frame;
		self.frame += op.symbol.size;
	}
	Cell*? value = self.bindings.get_ref(op.count);
	if (catch value) internal_error(op.token, "parameter `%s` is not available here", op.token.text);
	self.write(*value, { pointer, 0, false, op.token, self.address("%frame", offset), {} }, op.token, inside);
	if (op.operand != NO_ADDR) self.spills.set(op.count, op);
}

<*
 The type of an `any` binding is only known here, so is the size of its copy.
*>
fn void Lowerer.spill_any(&self, Op* op)
{
	if (op.operand != LATE_ADDR) return;
	Cell cell = *self.bindings.get_ref(op.count)!!;
	long size = cell.type.bytes(self.bits / 8);
	self.frame = align_up(self.frame, math::min(cell.type.align(self.bits / 8), MEMORY_ALIGNMENT));
	Op* copy = mem::tnew(Op, *op);
	copy.operand = self.frame;
	copy.symbol = mem::tnew(Symbol, { .kind = TYPE, .type = cell.type, .size = size });
	self.frame += size;
	self.write(cell, { pointer_to(cell.type), 0, false, op.token, self.address("%frame", copy.operand), {} }, op.token);
	self.spills.set(op.count, copy);
}

fn void Lowerer.spill_address(&self, Op* op)
{
	Op*? spill = self.spills.get(op.operand);
	if (catch spill) internal_error(op.token, "binding `%s` is not available here", op.token.text);
	self.stack.push({ pointer_to(spill.symbol.type), 0, false, op.token, self.address("%frame", spill.operand), {} });
}

<*
 Reads the member at `operand` through the pointer on the stack, or pushes its address.
*>
fn void Lowerer.member(&self, Op* op)
{
	Cell? popped = self.stack.pop();
	if (catch popped) missing_values(op.token, "not enough arguments to reach a member");
	Cell pointer = popped;
	if (!pointer.type.is_pointer()) fail(op.token, POINTER_EXPECTED, "expected a pointer to reach a member but got `%s`", pointer.type.label());
	if (op.kind == MEMBER_ADDR)
	{
		self.stack.push({ op.type, 0, false, op.token, self.address(pointer.ir, op.operand), {} });
		return;
	}
	self.read({ pointer_to(op.type), 0, false, op.token, self.address(pointer.ir, op.operand), {} }, op.token);
}

fn void Lowerer.declare_value(&self, String name, Cell cell, Token* token)
{
	Unit* unit = self.unit;
	sz file = unit.file_node(token.loc.file);
	sz variable = unit.node(string::tformat("!DILocalVariable(name: \"%s\", scope: !%d, file: !%d, line: %d, type: !%d)",
		name, self.scope, file, token.loc.line, unit.basic_node(cell.type)));
	self.ins("call void @llvm.dbg.value(metadata %s %s, metadata !%d, metadata !DIExpression())", self.ir_type(cell.type), cell.ir, variable);
}

<*
 A parameter whose address is taken lives in the frame: reading it reads the frame, so that the writes made
 through its address are seen.
*>
fn void Lowerer.push_binding(&self, Op* op)
{
	if (try spill = self.spills.get(op.operand))
	{
		DataType type = op.type == NO_TYPE ? spill.symbol.type : op.type;
		self.stack.push(self.load_value(type, "%frame", spill.operand + (op.depth ? spill.symbol.members[op.depth].offset : 0), op.token));
		return;
	}
	Cell*? value = self.bindings.get_ref(op.operand);
	if (catch value) internal_error(op.token, "binding `%s` is not available here", op.token.text);
	self.stack.push(op.type == NO_TYPE ? *value : value_at(value.leaves(), op.depth, op.type, op.token));
}

fn bool Lowerer.has_type(&self, Symbol* subject, long binding, Symbol* query, Token* token)
{
	TypeList types;
	String name;
	if (subject)
	{
		foreach (member : subject.members) types.push(member.type);
		name = subject.name;
	}
	else
	{
		Cell*? cell = self.bindings.get_ref(binding);
		if (catch cell) internal_error(token, "binding `%s` is not available here", token.text);
		foreach (leaf : cell.leaves()) types.push(leaf.type);
		name = cell.type.label();
	}
	return type_matches(&types, name, query, token);
}

fn void Lowerer.type_is(&self, Op* op)
{
	self.stack.push(known_cell(BOOL, (long)self.has_type(op.subject, op.operand, op.symbol, op.token), op.token, self.bits));
}

<*
 Replays an assertion that had to wait for the types inferred for `any` bindings.
*>
fn void Lowerer.static_assert(&self, Op* op)
{
	Stack stack;
	foreach (step : op.steps)
	{
		switch (step.kind)
		{
			case VALUE: stack.push(step.cell);
			case APPLY:
				self.reject_operator(&stack, step.intrinsic, step.token);
				apply(&stack, step.intrinsic, step.token, self.bits, null, step.type);
			case QUERY: stack.push(known_cell(BOOL, (long)self.has_type(null, step.binding, step.query, step.token), step.token, self.bits));
		}
	}
	if (stack.len() != 1 || !stack[0].known) fail(op.token, ASSERT_CONDITION, "the assertion is not a compile time condition");
	if (stack[0].value == 0) fail(op.token, ASSERTION_FAILED, "static assertion failed: %s", op.text);
}

fn Cell[] Lowerer.pop_arguments(&self, Signature* signature, Token* token, String name)
{
	Cell[] arguments = mem::talloc_array(Cell, signature.ins.len());
	for (sz i = signature.ins.len() - 1; i >= 0; i--)
	{
		if (signature.ins[i].is_union()) self.pack(self.stack.len(), signature.ins[i], token);
		Cell? cell = self.stack.pop();
		if (catch cell) missing_values(token, "not enough arguments for `%s`, expected: %s", name, describe_types(&signature.ins));
		if (!convertible(cell, signature.ins[i], self.bits))
		{
			String expected = signature.ins[i].label();
			report(cell.token, ARGUMENT_TYPE, "argument %d of `%s` must be %s `%s` but got `%s`", i + 1, name, article(expected), expected, cell.type.label());
			note(token.loc, "`%s` is called here", name);
			help(signature.ins[i].is_struct() ? "make the value from its members with `%s`" : "cast the value with `%s` if the conversion is wanted", cast_syntax(signature.ins[i]));
			abort_compilation();
		}
		arguments[i] = cast_cell(self, cell, signature.ins[i], self.bits);
	}
	return arguments;
}

fn void Lowerer.call(&self, Op* op)
{
	Function* callee = op.function;
	if (callee.caller_place) self.push_text(place_of(op.token), op.token);
	self.emit_call(callee, self.pop_arguments(&callee.signature, op.token, callee.name), op.token);
	if (!callee.noreturn) return;
	self.ins("unreachable");
	self.reachable = false;
}

fn String place_of(Token* token) => string::tformat("%s:%d:%d", token.loc.file, token.loc.line, token.loc.col);

<*
 Pushes a `str` known while compiling.
*>
fn void Lowerer.push_text(&self, String text, Token* token) => self.stack.push(self.text_cell(text, token));

fn Cell Lowerer.text_cell(&self, String text, Token* token)
{
	Cell[] parts = mem::talloc_array(Cell, 2);
	parts[0] = known_cell(UINT, text.len, token, self.bits);
	parts[1] = { pointer_to(UINT8), 0, false, token, string::tformat("@str.%d", self.unit.intern(text)), {} };
	return struct_cell(STR_TYPE, parts, token);
}

<*
 A function of `#pragma noreturn` stops the program: it never reaches a `ret` or its end.
*>
fn void Lowerer.check_returns(&self, Token* token)
{
	if (!self.function.noreturn) return;
	report(token, NORETURN_RETURNS, "the function `%s` has `#pragma noreturn` but can return here", self.function.name);
	note(self.function.token.loc, "`%s` is declared here", self.function.name);
	help("end every path with a call to a function that does not return, such as `os::exit`, or with a loop that never ends");
	abort_compilation();
}

<*
 `funcall`: the function pointer is on top of the stack, its arguments are below it.
*>
fn void Lowerer.funcall(&self, Op* op)
{
	Cell? popped = self.stack.pop();
	if (catch popped) missing_values(op.token, "not enough arguments for `funcall`");
	Cell target = popped;
	if (!target.type.base().is_function())
	{
		report(op.token, FUNCALL_TARGET, "`funcall` needs a function pointer but got `%s`", target.type.label());
		help("push the arguments, then the address of the function, from `addrof <function>` or a value of a function type");
		abort_compilation();
	}
	Signature* signature = &target.type.base().info().signature;
	self.emit_indirect_call(string::tformat("%s", target.ir), signature, self.pop_arguments(signature, op.token, "funcall"), op.token);
}

fn void Lowerer.emit_call(&self, Function* callee, Cell[] arguments, Token* token)
{
	self.function.uses.push(callee);
	self.emit_indirect_call(string::tformat("@%s", self.unit.symbol(callee)), &callee.signature, arguments, token);
}

fn void Lowerer.emit_indirect_call(&self, String target, Signature* signature, Cell[] arguments, Token* token)
{
	Unit* unit = self.unit;
	DString list;
	list.init(tmem);
	foreach (i, cell : leaves_of(arguments)) list.appendf("%s%s %s", i ? ", " : "", unit.parameter_type(cell.type), cell.ir);
	String call = string::tformat("call %s %s(%s)", unit.return_type(signature), target, list.str_view());
	DataType[] types = leaf_types(signature.outs.array_view());
	if (!types.len) return self.ins("%s", call);
	String result = self.def("%s", call);
	Cell[] leaves = mem::talloc_array(Cell, types.len);
	foreach (i, type : types) leaves[i] = { type, 0, false, token, types.len == 1 ? result : self.def("extractvalue %s %s, %d", unit.struct_type(types), result, i), {} };
	sz first;
	foreach (type : signature.outs)
	{
		self.stack.push(value_at(leaves, first, type, token));
		first += cells_of(type).len;
	}
}

<*
 A user defined operator that accepts the types on the stack replaces the intrinsic.
*>
fn bool Lowerer.call_operator(&self, Op* op)
{
	Program* program = self.unit.program;
	if (!overloadable(op.intrinsic)) return false;
	OperatorMatch found = program.find_operator(op.intrinsic, &self.stack);
	if (!found.operator)
	{
		List{Operator} made = self.generic_candidates(op.intrinsic, op.token);
		if (!made.len()) return false;
		found = { &made[0], made[0].reversed };
	}
	Operator* operator = found.operator;
	Cell[] arguments = mem::talloc_array(Cell, operator.params.len());
	foreach_r (&argument : arguments) *argument = self.stack.pop()!!;
	if (found.reversed) @swap(arguments[0], arguments[1]);
	self.emit_call(self.operator_function(operator, op.token), arguments, op.token);
	return true;
}

fn void Lowerer.return_values(&self, Op* op)
{
	self.check_returns(op.token);
	Signature* signature = &self.function.signature;
	self.pack_all(signature.outs.array_view(), op.token);
	if (!stack_converts(&self.stack, &signature.outs, self.bits))
	{
		report(op.token, FUNCTION_RESULT, "function `%s` must end with %s on the stack but ends with %s", self.function.name, code_or_nothing(describe_types(&signature.outs)), code_or_nothing(describe_stack(&self.stack)));
		foreach (cell : self.stack) note(cell.token.loc, "found `%s` here", cell.type.label());
		help("leave exactly the results on the stack before `end` or `ret`, drop the other values with `_`");
		abort_compilation();
	}
	foreach (i, &cell : self.stack) *cell = cast_cell(self, *cell, signature.outs[i], self.bits);
	self.reachable = false;
	Cell[] leaves = leaves_of(self.stack.array_view());
	switch (leaves.len)
	{
		case 0:
			self.ins("ret void");
		case 1:
			self.ins("ret %s %s", self.ir_type(leaves[0].type), leaves[0].ir);
		default:
			String type = self.unit.struct_type(leaf_types(signature.outs.array_view()));
			String aggregate = "undef";
			foreach (i, cell : leaves) aggregate = self.def("insertvalue %s %s, %s %s, %d", type, aggregate, self.ir_type(cell.type), cell.ir, i);
			self.ins("ret %s %s", type, aggregate);
	}
}

fn String Lowerer.assemble(&self)
{
	Unit* unit = self.unit;
	Function* function = self.function;
	DString out;
	out.init(tmem);
	DString parameters;
	parameters.init(tmem);
	foreach (i, type : leaf_types(function.signature.ins.array_view())) parameters.appendf("%s%s %%p%d", i ? ", " : "", unit.parameter_type(type), i);
	String attribute = function.inline_mode == ALWAYS ? " alwaysinline" : (function.inline_mode == NEVER ? " noinline" : "");
	// The floats of x87 have 80 bits: the results would not be those of the other targets.
	if (unit.target.linux && unit.target.arch == X86) attribute = string::tformat("%s \"target-features\"=\"+sse2\"", attribute);
	// In a library, the standard library is weak: the program that links it, or another library, has the same functions,
	// its methods such as `int:print` too. Its private functions stay internal: `std::io::finish` flushes the buffer of
	// the library, which a copy of the program would not see.
	bool standard = unit.options.library && is_standard(function, unit.options);
	String linkage = function.internal || (standard && function.is_private) ? "internal " : standard ? "weak " : "";
	out.appendf("define %s%s @%s(%s)%s !dbg !%d {\nentry:\n", linkage, unit.return_type(&function.signature), unit.symbol(function), parameters.str_view(), attribute, self.scope);
	if (self.frame > 0) out.appendf("  %%frame = alloca [%d x i8], align %d\n", self.frame, MEMORY_ALIGNMENT);
	foreach (slot : self.slots) out.append(slot);
	foreach (variable : function.locals)
	{
		sz file = unit.file_node(variable.token.loc.file);
		sz type = variable.type ? unit.type_node(variable.type) : unit.bytes_node(variable.size);
		sz node = unit.node(string::tformat("!DILocalVariable(name: \"%s\", scope: !%d, file: !%d, line: %d, type: !%d)", variable.name, self.scope, file, variable.token.loc.line, type));
		sz location = unit.location_node(variable.token, self.scope, self.scope_file);
		out.appendf("  call void @llvm.dbg.declare(metadata ptr %%frame, metadata !%d, metadata !DIExpression(DW_OP_plus_uconst, %d)), !dbg !%d\n", node, variable.offset, location);
	}
	out.append("  br label %start\nstart:\n");
	out.append(self.body.str_view());
	out.append("}\n\n");
	return out.str_view();
}

fn void Lowerer.end_defer(&self, Op* op)
{
	if (self.stack.len())
	{
		report(op.token, DEFER_STACK, "deferred code must leave the stack as it found it");
		note(op.token.loc, "it leaves: %s", describe_stack(&self.stack));
		help("drop or store the values that it pushes, it runs while its block is left");
		abort_compilation();
	}
	self.stack = self.hidden.pop()!!;
	deferring--;
}
