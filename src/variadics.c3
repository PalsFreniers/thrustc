module thrust;
import std::collections, std::math;

<*
 A `va_list` is the address of a block in the frame of the function that made it with `va_init`: its number of
 values (a `uint`, in 8 bytes) and the address of the room for its C form (`va_rebind`), then an entry for each
 value, then the values with their alignment, then that room. An entry is the `typeid` of the value (8 bytes), its
 address, the name of its type as a `str`, then for C its size (`uint32`), alignment (`uint16`) and promotion
 (`uint8`, see `VaPromotion`). `lib/std/crt/rebind.thrt` reads the same layout.
*>
const long VA_HEADER = 16;
// The room of the C form: the `va_list` of C (at most 32 bytes), then the values, each at most rounded up to 8
// bytes and aligned on 16.
const long VA_C_HEADER = 32;

enum VaPromotion : char
{
	NONE,      // The bytes as they are.
	SIGNED,    // A signed integer of less than 32 bits, extended to an `int` of C.
	UNSIGNED,  // An unsigned one or a `bool`, extended to an `int` of C.
	FLOAT,     // A `float32`, as a `double` of C.
}

fn VaPromotion promotion(DataType type, int word)
{
	DataType base = type.base();
	if (base == BOOL) return UNSIGNED;
	if (base == FLOAT32) return FLOAT;
	if (base.is_int() && base.width(word) < 32) return base.is_signed() ? SIGNED : UNSIGNED;
	return NONE;
}
const String[] VA_METHODS = { "len", "type", "type_name", "get", "is", "as" };

fn long Lowerer.va_entry_size(&self) => align_up(16 + 3 * (long)(self.bits / 8), 8);

fn bool is_va_method(String name)
{
	foreach (method : VA_METHODS) if (method == name) return true;
	return false;
}

<*
 The `typeid` of a type: the FNV-1a hash of its full name, the same in every compilation.
*>
fn long type_id(DataType type)
{
	ulong hash = 0xcbf29ce484222325;
	foreach (c : type.label())
	{
		hash ^= c;
		hash *= 0x100000001b3;
	}
	return (long)hash;
}

struct VaValue
{
	DataType type;
	sz       start;
	sz       count;
}

<*
 The cells of the stack from `height` up, as values: a struct is all of its cells.
*>
fn VaValue[] Lowerer.va_values(&self, sz height, Token* keyword, Token* end)
{
	List{VaValue} values;
	values.tinit();
	sz top = self.stack.len();
	sz i = height;
	while (i < top)
	{
		Cell cell = self.stack[i];
		if (!cell.group)
		{
			values.push({ cell.type, i, 1 });
			i++;
			continue;
		}
		DataType type = (DataType)(cell.group - 1);
		sz count = cells_of(type).len;
		// The cells of the same struct type just below the block: a whole number of values, or one is cut.
		sz below;
		if (i == height) while (below < height && self.stack[height - below - 1].group == cell.group) below++;
		sz run;
		while (i + run < top && self.stack[i + run].group == cell.group) run++;
		if (below % count || run % count)
		{
			report(keyword, VA_INIT_PART, "the values of `va_init` cut a `%s` in two", type.label());
			note(end.loc, "the block ends here");
			help("push the whole value inside the block, or none of it");
			abort_compilation();
		}
		for (sz k = 0; k < run; k += count) values.push({ type, i + k, count });
		i += run;
	}
	return values.array_view();
}

<*
 The end of `va_init`: the values that its block left above the stack it started from go into a block of
 the frame, and the stack gets its `va_list` instead.
*>
fn void Lowerer.va_close(&self, Op* op)
{
	sz height = self.va_heights.pop()!!;
	if (height > self.stack.len()) height = self.stack.len();
	Token* keyword = self.unit.program.ops[op.operand].token;
	VaValue[] values = self.va_values(height, keyword, op.token);
	long word = self.bits / 8;
	long entry = self.va_entry_size();
	long size = VA_HEADER + values.len * entry;
	long[] offsets = mem::talloc_array(long, values.len);
	long room = VA_C_HEADER;
	foreach (k, value : values)
	{
		size = align_up(size, value.type.align(word));
		offsets[k] = size;
		size += value.type.bytes(word);
		room += align_up(math::max(value.type.bytes(word), 8L), 8) + 16;
	}
	size = align_up(size, MEMORY_ALIGNMENT);
	long c_form = size;
	size += room;
	self.frame = align_up(self.frame, MEMORY_ALIGNMENT);
	String base = self.address("%frame", self.frame);
	self.frame += size;
	self.store_cell(known_cell(UINT, values.len, op.token, self.bits), base, 0);
	self.store_cell({ PTR, 0, false, op.token, self.address(base, c_form), 0 }, base, 8);
	DataType id_type = int_type(64, false, self.bits);
	foreach (k, value : values)
	{
		long at = VA_HEADER + k * entry;
		String name = value.type.label();
		Cell place = { pointer_to(value.type), 0, false, op.token, self.address(base, offsets[k]), 0 };
		self.store_cell(known_cell(id_type, type_id(value.type), op.token, self.bits), base, at);
		self.store_cell({ PTR, 0, false, op.token, place.ir, 0 }, base, at + 8);
		self.store_cell(known_cell(UINT, name.len, op.token, self.bits), base, at + 8 + word);
		self.store_cell({ pointer_to(UINT8), 0, false, op.token, string::tformat("@str.%d", self.unit.intern(name)), 0 }, base, at + 8 + 2 * word);
		self.store_cell(known_cell(UINT32, value.type.bytes(word), op.token, self.bits), base, at + 8 + 3 * word);
		self.store_cell(known_cell(UINT16, value.type.align(word), op.token, self.bits), base, at + 12 + 3 * word);
		self.store_cell(known_cell(UINT8, (long)promotion(value.type, self.bits).ordinal, op.token, self.bits), base, at + 14 + 3 * word);
		self.write(self.stack.array_view()[value.start:value.count], place, op.token, true);
	}
	self.drop_to(height);
	self.stack.push({ VA_LIST, 0, false, op.token, base, 0 });
}

fn void bad_va_method(Token* token, String message) @noreturn
{
	report(token, VA_METHOD_FORM, "%s", message);
	help("`i args :get[int]` reads the value `i` of `args` as an `int`, `i args :is[int]` tells whether it is one, `i args :as[Shape]` gives it as a value of the model `Shape` if its type satisfies it; `:len`, `:type` and `:type_name` take no type");
	abort_compilation();
}

<*
 `:len`, `:type`, `:type_name`, `:get[T]` and `:is[T]` of the `va_list` on top of the stack, the index below it.
*>
fn void Lowerer.va_method(&self, Op* op)
{
	bool typed = op.operand != 0;
	if (typed != (op.text == "get" || op.text == "is" || op.text == "as"))
	{
		bad_va_method(op.token, typed ? string::tformat("`:%s` of `va_list` takes no type between brackets", op.text) : string::tformat("`:%s` of `va_list` needs the type of the value between brackets: `:%s[int]`", op.text, op.text));
	}
	Cell list = self.stack.pop()!!;
	long word = self.bits / 8;
	Cell count = self.load_cell(UINT, list.ir, 0, op.token);
	if (op.text == "len")
	{
		self.stack.push(count);
		return;
	}
	Cell index = self.pop_cell(op);
	if (!index.type.base().is_int()) fail(op.token, INDEX_TYPE, "the index of `:%s` must be an integer but it is a `%s`", op.text, index.type.label());
	self.check_bounds(index, count, false, op.token);
	String offset = self.def("mul %s %s, %d", self.word_type, self.word(index), self.va_entry_size());
	String entry = self.def("getelementptr i8, ptr %s, %s %s", self.address(list.ir, VA_HEADER), self.word_type, offset);
	DataType id_type = int_type(64, false, self.bits);
	Cell id = self.load_cell(id_type, entry, 0, op.token);
	switch (op.text)
	{
		case "type":
			self.stack.push(id);
		case "type_name":
			self.push_name(entry, op.token);
		case "is":
			self.stack.push({ BOOL, 0, false, op.token, self.def("icmp eq i64 %s, %d", id.ir, type_id(op.type)), 0 });
		case "as":
			// An `option::Option` of the model: whether the type satisfies it, its table and the address of the value.
			String table = bare_model(op.type.info().symbol) ? entry : self.model_lookup(id.ir, op.type.info().symbol, op.token, op.space);
			self.stack.push({ BOOL, 0, false, op.token, self.def("icmp ne ptr %s, null", table), 0 });
			self.stack.push({ PTR, 0, false, op.token, table, 0 });
			self.stack.push(self.load_cell(PTR, entry, 8, op.token));
			foreach (&cell : self.stack.array_view()[self.stack.len() - 3..]) cell.group = group_of(op.symbol);
		case "get":
			long check = self.checks++;
			String same = self.def("icmp eq i64 %s, %d", id.ir, type_id(op.type));
			self.ins("br i1 %s, label %%C%d, label %%X%d", same, check, check);
			self.body.appendf("X%d:\n", check);
			self.va_wrong_type(entry, index, op.type, op.token);
			self.body.appendf("  unreachable\nC%d:\n", check);
			Cell place = self.load_cell(pointer_to(op.type), entry, 8, op.token);
			self.read(place, op.token, true);
	}
}

// The `str` at `entry` + `at`, by default the name of the type of an entry of a `va_list`.
fn void Lowerer.push_name(&self, String entry, Token* token, long at = 0)
{
	long word = self.bits / 8;
	if (!at) at = 8 + word;
	self.stack.push(self.load_cell(UINT, entry, at, token));
	self.stack.push(self.load_cell(pointer_to(UINT8), entry, at + word, token));
	foreach (&cell : self.stack.array_view()[self.stack.len() - 2..]) cell.group = group_of(STR_TYPE.info().symbol);
}

fn void Lowerer.drop_to(&self, sz height)
{
	while (self.stack.len() > height) (void)self.stack.pop();
}

<*
 Stops the program when the value is not of the type that `:get` reads: with the place and the two types when
 the standard library has the function for it, else on an invalid instruction.
*>
fn void Lowerer.va_wrong_type(&self, String entry, Cell index, DataType expected, Token* token)
{
	Function* stop = self.unit.program.find("std::crt::va_wrong_type");
	if (!stop)
	{
		self.unit.declare("declare void @llvm.trap()");
		self.ins("call void @llvm.trap()");
		return;
	}
	sz height = self.stack.len();
	self.push_text(place_of(token), token);
	self.stack.push(cast_cell(self, index, INT, self.bits));
	self.push_text(expected.label(), token);
	self.push_name(entry, token);
	Cell[] arguments = mem::talloc_array(Cell, self.stack.len() - height);
	arguments[..] = self.stack.array_view()[height..];
	self.drop_to(height);
	self.emit_call(stop, arguments, token);
}

<*
 Whether the `va_list` of C of the target is one of those that `std::crt::c_va_list` makes: those of System V on
 x86 and x64, of AAPCS64 on aarch64 but on the systems of Apple, and of the riscv psABI.
*>
fn bool rebinds(Target* target)
{
	if (target.os == "windows") return false;
	switch (target.arch)
	{
		case X86: case X64: case RISCV32: case RISCV64: return true;
		case AARCH64: return target.os != "macos" && target.os != "ios";
		default: return false;
	}
}

<*
 `va_rebind`: the `Cva_list` of the `va_list` on top of the stack, which `std::crt::c_va_list` fills.
*>
fn void Lowerer.va_rebind(&self, Op* op)
{
	Cell list = self.pop_cell(op);
	if (list.type != VA_LIST) fail(op.token, ARGUMENT_TYPE, "`va_rebind` takes a `va_list` but got `%s`", list.type.label());
	Target* target = self.unit.target;
	if (!rebinds(target))
	{
		report(op.token, VA_REBIND_TARGET, "`va_rebind` does not know the `va_list` of C on the target `%s`", target.name);
		help("it makes those of Linux, the BSD, Android and the targets without a system on x86, x64, aarch64 and riscv, and of macOS on x64");
		abort_compilation();
	}
	Function* rebind = self.unit.program.find("std::crt::c_va_list");
	if (!rebind)
	{
		report(op.token, VA_REBIND_LIBRARY, "`va_rebind` needs the function `std::crt::c_va_list` of the standard library");
		help("`std/crt` gives it to the programs that have a system; without one, write `addin \"std/crt/rebind\"`");
		abort_compilation();
	}
	Cell[] arguments = mem::talloc_array(Cell, 1);
	arguments[0] = list;
	self.emit_call(rebind, arguments, op.token);
}
