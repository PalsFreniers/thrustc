module thrust;
import std::collections;

struct SyscallAbi
{
	String    instruction;
	String[7] registers;
	String    result;
	String    clobbers;
}

fn SyscallAbi syscall_abi(Arch arch)
{
	switch (arch)
	{
		case X64:
			return {
				"syscall", { "rax", "rdi", "rsi", "rdx", "r10", "r8", "r9" }, "rax", "~{rcx},~{r11},~{memory}",
			};
		case X86:
			return {
				"int $$0x80", { "eax", "ebx", "ecx", "edx", "esi", "edi", "ebp" }, "eax", "~{memory}",
			};
		case AARCH64:
			return {
				"svc #0", { "x8", "x0", "x1", "x2", "x3", "x4", "x5" }, "x0", "~{memory}",
			};
		default:
			return {
				"ecall", { "x17", "x10", "x11", "x12", "x13", "x14", "x15" }, "x10", "~{memory}",
			};
	}
}

struct Lowerer
{
	Unit*                 unit;
	Function*               function;
	List{Stack}             hidden;  // The stacks below the deferred code being lowered.
	DString                 body;
	int                     bits;
	String                  word_type;
	int                     temps;
	String                  location;
	Stack                   stack;
	bool                    reachable;
	HashMap{sz, Stack}      states;
	HashMap{long, Cell}     bindings;
	HashMap{long, Op*}      spills;
	HashMap{String, bool}   slot_set;
	List{String}            slots;
	sz                      scope;
	sz                      scope_file;
	long                    frame;
	long                    checks;
	List{Cell[]}            saved;
	List{sz}                asserts; // The height of the stack at each open `assert`.
	List{sz}                va_heights; // The height of the stack at each open `va_init`.
}

fn String Lowerer.tmp(&self) => string::tformat("%%t%d", self.temps++);

fn void Lowerer.ins(&self, String fmt, args...)
{
	self.body.append("  ");
	self.body.appendf(fmt, ...args);
	self.body.append(self.location);
	self.body.append_char('\n');
}

fn String Lowerer.def(&self, String fmt, args...)
{
	String name = self.tmp();
	self.body.appendf("  %s = ", name);
	self.body.appendf(fmt, ...args);
	self.body.append(self.location);
	self.body.append_char('\n');
	return name;
}

fn String ir_type(DataType value, int word)
{
	DataType type = value.base();
	if (type == BOOL) return "i1";
	if (type.is_address()) return "ptr";
	if (type.is_float()) return type.width(word) == 32 ? "float" : "double";
	if (type.is_union()) return string::tformat("i%d", type.bytes(word / 8) * 8);
	if (type == STRING || type.is_struct()) unreachable();
	return string::tformat("i%d", type.width(word));
}

fn String Lowerer.ir_type(&self, DataType type) => ir_type(type, self.bits);

fn String Lowerer.extend(&self, String value, int from, int to, bool is_signed)
{
	if (from == to) return value;
	if (from > to) return self.def("trunc i%d %s to i%d", from, value, to);
	return self.def("%s i%d %s to i%d", is_signed ? "sext" : "zext", from, value, to);
}

<*
 The value of an integer, a boolean or a pointer as an integer of `width` bits.
*>
fn void untyped_access(Token* token, String word, DataType type) @noreturn
{
	report(token, POINTER_EXPECTED, "`%s` needs a typed pointer but got `%s`", word, type.label());
	help("use `%s8`, `%s16`, `%s32` or `%s64` for an untyped address, or cast it to a `ptr T`", word, word, word, word);
	abort_compilation();
}

fn String Lowerer.to_width(&self, Cell cell, int width)
{
	DataType type = cell.type.base();
	if (type.is_struct())
	{
		report(cell.token, STRUCT_AS_INTEGER, "%s `%s` is not one integer or address", article(cell.type.label()), cell.type.label());
		help("replace it by its members with `flatout`: a `str` gives its length, then its address");
		abort_compilation();
	}
	if (type.is_float())
	{
		report(cell.token, FLOAT_AS_INTEGER, "a `%s` cannot be used as an integer", cell.type.label());
		help("convert it with a cast first, for example `@int`");
		abort_compilation();
	}
	if (type.is_address()) return self.extend(self.def("ptrtoint ptr %s to %s", cell.ir, self.word_type), self.bits, width, false);
	if (type == BOOL) return self.extend(cell.ir, 1, width, false);
	return self.extend(cell.ir, type.width(self.bits), width, type.is_signed());
}

fn String Lowerer.cast(&self, Cell cell, DataType target)
{
	DataType from = cell.type.base();
	DataType to = target.base();
	if (from.is_float() || to.is_float()) return self.cast_float(cell, from, to);
	if (from.is_address() && to.is_address()) return cell.ir;
	if (to == BOOL)
	{
		if (from == BOOL) return cell.ir;
		String number = from.is_address() ? self.to_width(cell, self.bits) : cell.ir;
		return self.def("icmp ne i%d %s, 0", from.is_address() ? self.bits : from.width(self.bits), number);
	}
	if (to.is_address()) return self.def("inttoptr %s %s to ptr", self.word_type, self.to_width(cell, self.bits));
	return self.to_width(cell, to.width(self.bits));
}

fn String Lowerer.flag_minus(&self, Cell[] c, DataType type)
{
	String t = self.ir_type(type);
	String inverted = self.def("xor %s %s, -1", t, self.operand(c[0], type));
	return self.def("and %s %s, %s", t, self.operand(c[1], type), inverted);
}

fn String Lowerer.to_float(&self, Cell cell, DataType to)
{
	DataType from = cell.type.base();
	if (!from.is_float()) return self.def("%s i%d %s to %s", from.is_signed() ? "sitofp" : "uitofp", from.width(self.bits), cell.ir, self.ir_type(to));
	int source = from.width(self.bits);
	int wanted = to.width(self.bits);
	if (source == wanted) return cell.ir;
	return self.def("%s %s %s to %s", source < wanted ? "fpext" : "fptrunc", self.ir_type(from), cell.ir, self.ir_type(to));
}

<*
 A float becomes an integer by saturation, and NaN gives 0: the saturating intrinsics do exactly that.
*>
fn String Lowerer.cast_float(&self, Cell cell, DataType from, DataType to)
{
	if (to.is_float()) return self.to_float(cell, to);
	int width = to.width(self.bits);
	String name = string::tformat("llvm.%s.sat.i%d.f%d", to.is_signed() ? "fptosi" : "fptoui", width, from.width(self.bits));
	self.unit.declare(string::tformat("declare i%d @%s(%s)", width, name, self.ir_type(from)));
	return self.def("call i%d @%s(%s %s)", width, name, self.ir_type(from), cell.ir);
}

<*
 Comparisons are IEEE ones, and `min` and `max` give the operand that is not NaN.
*>
fn String Lowerer.float_op(&self, Intrinsic op, Cell[] c, DataType type)
{
	String t = self.ir_type(type);
	String r = self.to_float(c[0], type);
	String l = self.to_float(c[1], type);
	switch (op)
	{
		case PLUS: return self.def("fadd %s %s, %s", t, l, r);
		case MINUS: return self.def("fsub %s %s, %s", t, l, r);
		case MUL:  return self.def("fmul %s %s, %s", t, l, r);
		case DIV:  return self.def("fdiv %s %s, %s", t, l, r);
		case EQ:   return self.def("fcmp oeq %s %s, %s", t, l, r);
		case NE:   return self.def("fcmp une %s %s, %s", t, l, r);
		case GT:   return self.def("fcmp ogt %s %s, %s", t, l, r);
		case LT:   return self.def("fcmp olt %s %s, %s", t, l, r);
		case GE:   return self.def("fcmp oge %s %s, %s", t, l, r);
		case LE:   return self.def("fcmp ole %s %s, %s", t, l, r);
		case MAX:
		case MIN:
			String better = self.def("fcmp %s %s %s, %s", op == MAX ? "ogt" : "olt", t, l, r);
			String chosen = self.def("select i1 %s, %s %s, %s %s", better, t, l, t, r);
			String missing = self.def("fcmp uno %s %s, %s", t, r, r);
			return self.def("select i1 %s, %s %s, %s %s", missing, t, l, t, chosen);
		default:
			unreachable();
	}
}

fn String Lowerer.operand(&self, Cell cell, DataType type) => type.base().is_address() || type.base() == BOOL ? cell.ir : self.to_width(cell, type.width(self.bits));

<*
 `c[0]` is the top of the stack and `type` the type that the operands are converted to.
*>
fn String Lowerer.value_op(&self, Intrinsic op, Cell[] c, DataType result, DataType type)
{
	String t = self.ir_type(type);
	bool is_signed = type.base().is_signed();
	String r = self.operand(c[0], type);
	String l = c.len > 1 ? self.operand(c[1], type) : "";
	switch (op)
	{
		case PLUS: return self.def("add %s %s, %s", t, l, r);
		case MINUS: return self.def("sub %s %s, %s", t, l, r);
		case MUL:  return self.def("mul %s %s, %s", t, l, r);
		case DIV:  return self.def("%s %s %s, %s", is_signed ? "sdiv" : "udiv", t, l, r);
		case MOD:  return self.def("%s %s %s, %s", is_signed ? "srem" : "urem", t, l, r);
		case SHR:
		case SHL:
			String count = self.def("and %s %s, %d", t, r, type.width(self.bits) - 1);
			return self.def("%s %s %s, %s", op == SHL ? "shl" : (is_signed ? "ashr" : "lshr"), t, l, count);
		case AND:  return self.def("and %s %s, %s", t, l, r);
		case OR:   return self.def("or %s %s, %s", t, l, r);
		case XOR:  return self.def("xor %s %s, %s", t, l, r);
		case NOT:  return self.def("xor %s %s, -1", t, r);
		case INV:  return self.def("xor i1 %s, true", r);
		case EQ:   return self.def("icmp eq %s %s, %s", t, l, r);
		case NE:   return self.def("icmp ne %s %s, %s", t, l, r);
		case GT:   return self.def("icmp %sgt %s %s, %s", is_signed ? "s" : "u", t, l, r);
		case LT:   return self.def("icmp %slt %s %s, %s", is_signed ? "s" : "u", t, l, r);
		case GE:   return self.def("icmp %sge %s %s, %s", is_signed ? "s" : "u", t, l, r);
		case LE:   return self.def("icmp %sle %s %s, %s", is_signed ? "s" : "u", t, l, r);
		case MAX:
		case MIN:
			String chosen = self.def("icmp %s%s %s %s, %s", is_signed ? "s" : "u", op == MAX ? "gt" : "lt", t, l, r);
			return self.def("select i1 %s, %s %s, %s %s", chosen, t, l, t, r);
		default:
			unreachable();
	}
}

<*
 `ptr + int`, `ptr - int` and `ptr - ptr`: a typed pointer moves in units of its element.
*>
fn String Lowerer.pointer_op(&self, Intrinsic op, Cell[] c, DataType result, DataType shape)
{
	String t = self.word_type;
	long size = pointee_size(shape, self.bits);
	if (c[0].type.is_pointer() && c[1].type.is_pointer())
	{
		String a = self.to_width(c[1], self.bits);
		String b = self.to_width(c[0], self.bits);
		String difference = self.def("sub %s %s, %s", t, a, b);
		return size == 1 ? difference : self.def("sdiv exact %s %s, %d", t, difference, size);
	}
	Cell pointer = c[0].type.is_pointer() ? c[0] : c[1];
	Cell index = c[0].type.is_pointer() ? c[1] : c[0];
	String offset = self.to_width(index, self.bits);
	if (size != 1) offset = self.def("mul %s %s, %d", t, offset, size);
	if (op == MINUS) offset = self.def("sub %s 0, %s", t, offset);
	return self.def("getelementptr i8, ptr %s, %s %s", pointer.ir, t, offset);
}

fn int memory_width(Intrinsic op)
{
	switch (op)
	{
		case LOAD: case STORE:     return 8;
		case LOAD16: case STORE16: return 16;
		case LOAD32: case STORE32: return 32;
		default:                   return 64;
	}
}

fn Member[] cells_of(DataType type)
{
	if (type.is_struct()) return type.info().symbol.members.array_view();
	Member[] cell = mem::talloc_array(Member, 1);
	cell[0] = { "", type, 0 };
	return cell;
}

fn String Lowerer.address(&self, String pointer, long offset) => offset == 0 ? pointer : self.def("getelementptr inbounds i8, ptr %s, %s %d", pointer, self.word_type, offset);

fn Cell Lowerer.load_cell(&self, DataType type, String pointer, long offset, Token* token)
{
	String address = self.address(pointer, offset);
	if (type.base() == BOOL)
	{
		String byte = self.def("load i8, ptr %s, align 1", address);
		return { type, 0, false, token, self.def("icmp ne i8 %s, 0", byte), {} };
	}
	return { type, 0, false, token, self.def("load %s, ptr %s, align 1", self.ir_type(type), address), {} };
}

<*
 The value at an address, without the operators `,` of the program.
*>
fn Cell Lowerer.load_value(&self, DataType type, String pointer, long offset, Token* token)
{
	if (!type.is_struct()) return self.load_cell(type, pointer, offset, token);
	Member[] members = cells_of(type);
	Cell[] parts = mem::talloc_array(Cell, members.len);
	foreach (i, member : members) parts[i] = self.load_cell(member.type, pointer, offset + member.offset, token);
	return struct_cell(type, parts, token);
}

fn void Lowerer.store_cell(&self, Cell cell, String pointer, long offset)
{
	String address = self.address(pointer, offset);
	if (cell.type.base() == BOOL)
	{
		self.ins("store i8 %s, ptr %s, align 1", self.def("zext i1 %s to i8", cell.ir), address);
		return;
	}
	self.ins("store %s %s, ptr %s, align 1", self.ir_type(cell.type), cell.ir, address);
}

<*
 Reads through a typed pointer: the `,` operator of that pointer type, or the native read, which goes
 field by field so that the operators of the types of the fields apply.
*>
fn void Lowerer.read(&self, Cell pointer, Token* token, bool native = false)
{
	Function* custom = native ? null : self.accessor(LOAD_T, pointer.type, token);
	if (custom)
	{
		Cell[] arguments = mem::talloc_array(Cell, 1);
		arguments[0] = pointer;
		self.emit_call(custom, arguments, token);
		return;
	}
	DataType type = pointer.type.pointee();
	if (!type.is_struct())
	{
		self.stack.push(self.load_cell(type, pointer.ir, 0, token));
		return;
	}
	sz first = self.stack.len();
	foreach (field : type.info().symbol.fields) self.read(self.field_pointer(pointer, field, token), token, native);
	Cell[] parts = leaves_of(self.stack.array_view()[first..]);
	self.drop_to(first);
	self.stack.push(struct_cell(type, parts, token));
}

<*
 Writes a value through a typed pointer, the opposite of `read`.
*>
fn void Lowerer.write(&self, Cell value, Cell pointer, Token* token, bool native = false)
{
	Function* custom = native ? null : self.accessor(STORE_T, pointer.type, token);
	if (custom)
	{
		Cell[] arguments = mem::talloc_array(Cell, 2);
		arguments[0] = value;
		arguments[1] = pointer;
		self.emit_call(custom, arguments, token);
		return;
	}
	DataType type = pointer.type.pointee();
	if (!type.is_struct())
	{
		self.store_cell(value, pointer.ir, 0);
		return;
	}
	sz first;
	foreach (field : type.info().symbol.fields)
	{
		self.write(value_at(value.parts, first, field.type, token), self.field_pointer(pointer, field, token), token);
		first += cells_of(field.type).len;
	}
}

fn Cell Lowerer.field_pointer(&self, Cell pointer, Field field, Token* token) => { pointer_to(field.type), 0, false, token, self.address(pointer.ir, field.offset), {} };

fn void Lowerer.effect(&self, Intrinsic op, Cell[] c, Stack* stack, Token* token)
{
	String t = self.word_type;
	switch (op)
	{
		case LOAD: case LOAD16: case LOAD32: case LOAD64:
			if (!c[0].type.is_pointer()) fail(token, OPERAND_TYPES, "invalid argument type for the `%s` intrinsic: got `%s`", op.word, c[0].type.label());
			int width = memory_width(op);
			stack.push({ int_type(width, false, self.bits), 0, false, token, self.def("load i%d, ptr %s, align 1", width, c[0].ir), {} });
		case STORE: case STORE16: case STORE32: case STORE64:
			if (!c[0].type.is_pointer()) fail(token, OPERAND_TYPES, "invalid argument type for the `%s` intrinsic: got `%s`", op.word, c[0].type.label());
			int width = memory_width(op);
			self.ins("store i%d %s, ptr %s, align 1", width, self.to_width(c[1], width), c[0].ir);
		case LOAD_T:
			if (!c[0].type.is_typed_pointer()) untyped_access(token, ",", c[0].type);
			self.read(c[0], token);
		case STORE_T:
			DataType target = c[0].type.is_typed_pointer() ? c[0].type.pointee() : NO_TYPE;
			if (target != NO_TYPE && target.is_union() && c[1].type != target)
			{
				stack.push(c[1]);
				self.pack(stack.len(), target, token);
				c[1] = stack.pop()!!;
			}
			if (!c[0].type.is_typed_pointer()) untyped_access(token, ".", c[0].type);
			if (!convertible(c[1], target, self.bits))
			{
				report(c[1].token, STORE_TYPE, "cannot store %s `%s` as %s `%s` through `%s`", article(c[1].type.label()), c[1].type.label(), article(target.label()), target.label(), c[0].type.label());
				note(token.loc, "stored here");
				help(target.is_struct() ? "make the value from its members with `%s`" : "cast the value first with `%s`, or store through a pointer of its type", cast_syntax(target));
				abort_compilation();
			}
			self.write(cast_cell(self, c[1], target, self.bits), c[0], token);
		default:
			self.syscall(op, c, stack, token);
	}
}

fn void Lowerer.syscall(&self, Intrinsic op, Cell[] c, Stack* stack, Token* token)
{
	Target* target = self.unit.target;
	if (!target.linux)
	{
		report(token, LINUX_ONLY, "the `%s` intrinsic is only available on Linux targets", op.word);
		help("system calls are those of Linux, on other targets call the functions of the system with `extern`");
		abort_compilation();
	}
	SyscallAbi abi = syscall_abi(target.arch);
	DString constraints;
	DString arguments;
	constraints.init(tmem);
	arguments.init(tmem);
	constraints.appendf("={%s}", abi.result);
	foreach (i, cell : c)
	{
		constraints.appendf(",{%s}", abi.registers[i]);
		arguments.appendf("%s%s %s", i ? ", " : "", self.word_type, self.to_width(cell, self.bits));
	}
	constraints.appendf(",%s", abi.clobbers);
	String result = self.def("call %s asm sideeffect \"%s\", \"%s\"(%s)", self.word_type, abi.instruction, constraints.str_view(), arguments.str_view());
	stack.push({ INT, 0, false, token, result, {} });
}
