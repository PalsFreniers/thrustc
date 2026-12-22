module thrust;
import std::collections, std::math;

const long MAX_FLAT_ARRAY = 4096;

alias TokenList = List{Token*};
alias Parts = List{TokenList};

<*
 `array T`: the length and the address of elements, like `str`.
*>
fn Symbol* Parser.slice_symbol(&self, Symbol* element)
{
	if (try found = find_aggregate(element.type, 0, true)) return found.info().symbol;
	DataType data = pointer_to(element.type);
	Symbol* symbol = mem::tnew(Symbol, { .kind = TYPE, .name = string::tformat("array %s", element.type.label()), .is_struct = true, .size = 2 * self.bytes, .align = self.bytes });
	symbol.members.push({ "len", UINT, 0 });
	symbol.members.push({ "data", data, self.bytes });
	symbol.fields.push({ "len", UINT, 0, null });
	symbol.fields.push({ "data", data, self.bytes, null });
	symbol.type = structure_of(symbol);
	symbol.type.info().pointee = element.type;
	symbol.type.info().slice = true;
	return symbol;
}

<*
 `alloc T name N end` in a struct or a union: N elements in place, one field each.
*>
fn Symbol* Parser.array_symbol(&self, Symbol* element, long count)
{
	if (try found = find_aggregate(element.type, count, false)) return found.info().symbol;
	Symbol* symbol = mem::tnew(Symbol, { .kind = TYPE, .name = string::tformat("%s[%d]", element.type.label(), count), .is_struct = true, .size = count * element.size, .align = element.align });
	for (long i = 0; i < count; i++)
	{
		long offset = i * element.size;
		symbol.fields.push({ string::tformat("%d", i), element.type, offset, null });
		foreach (member : element.members) symbol.members.push({ member.name.len ? string::tformat("%d.%s", i, member.name) : string::tformat("%d", i), member.type, offset + member.offset });
	}
	symbol.type = structure_of(symbol);
	symbol.type.info().pointee = element.type;
	symbol.type.info().count = count;
	return symbol;
}

fn long Parser.size_expr(&self, Token* name, long minimum)
{
	Cell size = self.eval(name);
	if (!size.type.is_int()) fail(name, ALLOC_SIZE, "the size of `alloc` must be an integer but it is %s `%s`", article(size.type.label()), size.type.label());
	if (size.value < minimum)
	{
		report(name, ALLOC_SIZE, "the size of `alloc` must be at least %d", minimum);
		help("an `alloc` reserves at least one element, use a pointer for memory that may be empty");
		abort_compilation();
	}
	return size.value;
}

<*
 A member of a struct or of a union: `<type> <name>`, or `alloc <type> <name> <count> end` for an array.
*>
fn Symbol* Parser.member_decl(&self, Token* first, Token** name, String what)
{
	if (first.kind != KEYWORD || first.keyword != MEMORY)
	{
		if (!is_type_start(first)) fail(first, EXPECTED_TYPE, "expected the type of a %s member but found %s", what, first.kind.label);
		Symbol* type = self.type_expr(first);
		if ((type.is_struct || type.type.is_union()) && type.size == 0)
		{
			report(first, RECURSIVE_TYPE, "%s `%s` cannot contain itself", type.type.is_union() ? "union" : "struct", type.name);
			help("its size would be infinite, use a pointer to it: `ptr %s`", type.name);
			abort_compilation();
		}
		*name = self.expect(first, WORD, string::tformat("%s member name", what));
		return type;
	}
	Symbol* element = self.type_expr(self.expect_type(first));
	*name = self.expect(first, WORD, "member name");
	long count = self.size_expr(*name, 1);
	if (count > MAX_FLAT_ARRAY)
	{
		report(*name, ARRAY_LIMIT, "an array member holds at most %d elements", MAX_FLAT_ARRAY);
		help("use a pointer to a larger `alloc` instead");
		abort_compilation();
	}
	return self.array_symbol(element, count);
}

fn void duplicate_member(Token* member, String what) @noreturn
{
	report(member, DUPLICATE_MEMBER, "member name `%s` already exists in the %s", member.text, what);
	help("give each member its own name");
	abort_compilation();
}

fn void empty_aggregate(Token* name, String what) @noreturn
{
	report(name, EMPTY_AGGREGATE, "a %s needs at least one member", what);
	help("declare its members before `end`, each as `<type> <name>`");
	abort_compilation();
}

fn void out_of_bounds(Token* token, String fmt, args...) @noreturn
{
	report(token, OUT_OF_BOUNDS, fmt, ...args);
	help("the elements go from 0 to the length minus 1, and a negative bound counts from the end");
	abort_compilation();
}

fn void bad_range(Token* token, String message) @noreturn
{
	report(token, RANGE_SYNTAX, "%s", message);
	help("write it as `[ start : stop ]`, or `[ start : stop : step ]` for `range`, each part being optional");
	abort_compilation();
}

fn void Parser.union_type(&self, Token* keyword)
{
	Pending pending = self.take_pending();
	self.reject_pragmas(&pending, keyword, false, false, true);
	self.top_level(keyword);
	Token* name = self.expect(keyword, WORD, "union name");
	if (name.text.contains("[")) return self.generic_declaration(keyword, name, &pending);
	self.check_new(name);
	self.union_members(name, self.qualified(name.text), &pending);
}

<*
 The members of the union `text` up to `end`, `name` being where it is declared.
*>
fn void Parser.union_members(&self, Token* name, String text, Pending* pending)
{
	Symbol* type = self.declare(text, { .kind = TYPE, .token = name, .align = 1 });
	type.type = structure_of(type, UNION);
	type.members.push({ "", type.type, 0 });
	self.read_claims(text);
	long size;
	while (true)
	{
		Token*? popped = self.next();
		if (catch popped) unclosed_definition(name, "expected `end` at the end of the union definition");
		if (popped.kind == KEYWORD && popped.keyword == END) break;
		Token* member;
		Symbol* source = self.member_decl(popped, &member, "union");
		foreach (existing : type.fields) if (existing.name == member.text) duplicate_member(member, "union");
		type.fields.push({ member.text, source.type, 0, member });
		size = math::max(size, source.size);
		type.align = math::max(type.align, pending.pack ? math::min(source.align, (long)pending.pack) : source.align);
	}
	if (type.fields.len() == 0) empty_aggregate(name, "union");
	type.size = align_up(size, type.align);
}

<*
 The values of a union are made from the value of one of its members: the one that takes the most cells at `end` on
 the stack, an array member taking one for each element. They go through memory, so that the bytes are the ones of
 the member.
*>
fn sz Lowerer.pack(&self, sz end, DataType type, Token* token)
{
	if (end > 0 && self.stack[end - 1].type == type) return end - 1;
	Field* chosen;
	sz taken;
	foreach (&field : type.info().symbol.fields)
	{
		DataType[] pieces = field.type.is_array() ? field.type.pieces() : (DataType[]){ field.type };
		if (pieces.len > end || pieces.len < taken) continue;
		bool same = true;
		foreach (i, piece : pieces) if (self.stack[end - pieces.len + i].type != piece) same = false;
		if (!same) continue;
		if (pieces.len == taken && chosen.type != field.type)
		{
			report(token, UNION_AMBIGUOUS, "the values on the stack can be the member `%s` or `%s` of `%s`", chosen.name, field.name, type.label());
			help("write the member through a `ptr` to it, then read the union back with `,`");
			abort_compilation();
		}
		if (pieces.len > taken)
		{
			chosen = field;
			taken = pieces.len;
		}
	}
	if (!chosen)
	{
		DString names;
		names.init(tmem);
		foreach (field : type.info().symbol.fields) names.appendf("%s`%s %s`", names.len() ? ", " : "", field.type.label(), field.name);
		report(token, UNION_MISMATCH, "the values on the stack are none of the members of `%s`", type.label());
		help("push the values of one member with its exact types: %s", names.str_view());
		abort_compilation();
	}
	sz start = end - taken;
	String slot = self.scratch(type);
	Cell[] leaves = leaves_of(self.stack.array_view()[start:taken]);
	foreach (i, cell : cells_of(chosen.type)) self.store_cell(leaves[i], slot, cell.offset);
	self.replace(start, end, self.load_cell(type, slot, 0, token));
	return start;
}

<*
 Puts `value` in place of the cells of the stack from `start` to `end`.
*>
fn void Lowerer.replace(&self, sz start, sz end, Cell value)
{
	Stack rebuilt;
	rebuilt.push_all(self.stack.array_view()[:start]);
	rebuilt.push(value);
	rebuilt.push_all(self.stack.array_view()[end..]);
	self.stack = rebuilt;
}

<*
 Makes one struct or union of `type` from the cells that end at `end` on the stack: the value itself, or one value for
 each of its `pieces`. Gives the place of the value; not found when the cells are not those values.
*>
fn sz? Lowerer.gather(&self, sz end, DataType type, Token* token)
{
	if (end > 0 && self.stack[end - 1].type == type) return end - 1;
	if (type.is_union()) return self.pack(end, type, token);
	if (type.info().symbol.model) return NOT_FOUND~;
	DataType[] pieces = type.pieces();
	Cell[] values = mem::talloc_array(Cell, pieces.len);
	sz start = end;
	foreach_r (i, piece : pieces)
	{
		if (!start) return NOT_FOUND~;
		if (piece.is_union())
		{
			sz before = self.stack.len();
			start = self.pack(start, piece, token);
			end -= before - self.stack.len();
		}
		else if (!convertible(self.stack[--start], piece, self.bits))
		{
			return NOT_FOUND~;
		}
		values[i] = cast_cell(self, self.stack[start], piece, self.bits);
	}
	self.replace(start, end, struct_cell(type, leaves_of(values), token));
	return start;
}

fn void Lowerer.not_gathered(&self, sz end, DataType type, Token* token, Code code) @noreturn
{
	if (type.info().symbol.model)
	{
		String got = end ? self.stack[end - 1].type.label() : "nothing";
		report(token, code, "expected a value of the model `%s` but got `%s`", type.label(), got);
		help("make one from the address of a value with `%s`", cast_syntax(type));
		abort_compilation();
	}
	DataType[] pieces = type.pieces();
	List{DataType} wanted;
	wanted.tinit();
	wanted.push_all(pieces);
	Stack found;
	found.tinit();
	sz count = math::min(end, pieces.len);
	found.push_all(self.stack.array_view()[end - count:count]);
	report(token, code, "%s `%s` is made of `%s` but the stack has %s", article(type.label()), type.label(), describe_types(&wanted), code_or_nothing(describe_stack(&found)));
	foreach (cell : found) if (cell.token) note(cell.token.loc, "the `%s` comes from here", cell.type.label());
	help("push a `%s`, or the values of its members in their order", type.label());
	abort_compilation();
}

<*
 `@Vec`: the struct or the union made of the values of its members. A struct whose members are the same, such as the
 source of a `type`, only changes its type.
*>
fn void Lowerer.make(&self, Op* op)
{
	sz end = self.stack.len();
	if (!end) missing_values(op.token, "`%s` takes the members of `%s`, but the stack is empty", op.token.text, op.type.label());
	Cell* top = self.stack.get_ref(end - 1);
	if (top.type != op.type && top.type.is_struct() && op.type.is_struct() && same_fields(top.type, op.type))
	{
		*top = struct_cell(op.type, top.parts, op.token);
		return;
	}
	if (catch self.gather(end, op.type, op.token)) self.not_gathered(end, op.type, op.token, INVALID_CAST);
}

fn bool same_fields(DataType a, DataType b)
{
	List{Field}* fields = &a.info().symbol.fields;
	List{Field}* others = &b.info().symbol.fields;
	if (fields.len() != others.len()) return false;
	foreach (i, field : *fields)
	{
		Field other = (*others)[i];
		if (field.name != other.name || field.type != other.type || field.offset != other.offset || field.token != other.token) return false;
	}
	return true;
}

<*
 `flatout`: the members of the struct on top of the stack in its place, the first one deepest.
*>
fn void Lowerer.flatout(&self, Op* op)
{
	Cell value = self.pop_cell(op);
	if (!value.type.is_struct() || value.type.info().symbol.model)
	{
		report(op.token, NOT_A_STRUCT, "`flatout` takes a struct, a `str` or an `array`, but got %s `%s`", article(value.type.label()), value.type.label());
		note(value.token.loc, "it comes from here");
		help(value.type.is_union() ? "a union has no fixed member: bind it with `let`, then read one of its members" : "it replaces a value by its members, this one has none");
		abort_compilation();
	}
	sz first;
	foreach (piece : value.type.pieces())
	{
		self.stack.push(value_at(value.parts, first, piece, op.token));
		first += cells_of(piece).len;
	}
}

fn String Lowerer.scratch(&self, DataType type)
{
	self.frame = align_up(self.frame, MEMORY_ALIGNMENT);
	long offset = self.frame;
	self.frame += type.bytes(self.bits / 8);
	return self.address("%frame", offset);
}

<*
 Makes the structs and the unions of `types`, the types of the values that end at the top of the stack.
*>
fn void Lowerer.pack_all(&self, DataType[] types, Token* token)
{
	sz cursor = self.stack.len();
	foreach_r (type : types)
	{
		if (cursor == 0) return;
		sz? start = type.has_fields() ? self.gather(cursor, type, token) : cursor - 1;
		if (catch start) return;
		cursor = start;
	}
}

fn void Lowerer.pack_bindings(&self, Op* op)
{
	if (op.operand)
	{
		Cell[] copy = mem::talloc_array(Cell, self.stack.len());
		copy[..] = self.stack.array_view()[..];
		self.saved.push(copy);
	}
	sz cursor = self.stack.len();
	foreach_r (symbol : op.bound)
	{
		if (cursor == 0) return;
		if (!symbol || !symbol.type.has_fields())
		{
			cursor--;
			continue;
		}
		sz? start = self.gather(cursor, symbol.type, op.token);
		if (catch start) self.not_gathered(cursor, symbol.type, op.token, BINDING_TYPE);
		cursor = start;
	}
}

fn void Lowerer.restore(&self)
{
	Cell[] cells = self.saved.pop()!!;
	self.stack.clear();
	self.stack.push_all(cells);
}

fn Cell Lowerer.pop_cell(&self, Op* op)
{
	Cell? popped = self.stack.pop();
	if (catch popped) missing_values(op.token, "not enough arguments for `%s`", op.token.text);
	return popped;
}

<*
 Pops an `array T` or a `str`: its length and the address of its elements.
*>
fn Cell Lowerer.pop_view(&self, Op* op, Cell* length)
{
	Cell view = self.pop_cell(op);
	if (!view.type.is_slice() && view.type != STR_TYPE)
	{
		report(op.token, POINTER_EXPECTED, "`%s` needs an `array` or a `str` but got %s `%s`", op.token.text, article(view.type.label()), view.type.label());
		help("make one from a length and an address with `@array(int)`, or define `operator at` for a type of the program");
		abort_compilation();
	}
	*length = view.parts[0];
	return view.parts[1];
}

fn String Lowerer.word(&self, Cell cell) => self.to_width(cell, self.bits);

<*
 Checks `value < limit`, or `value <= limit` when `inclusive`, both being unsigned words: a negative value
 is out of bounds. Known values are checked by the compiler, the others when the program runs.
*>
fn void Lowerer.check_bounds(&self, Cell value, Cell limit, bool inclusive, Token* token, Cell[] range = {})
{
	bool unsafe = self.unit.options.unsafe_arrays;
	if (value.known && limit.known)
	{
		if (value.value >= 0 && (inclusive ? value.value <= limit.value : value.value < limit.value)) return;
		if (!unsafe) out_of_bounds(token, "the index %d is out of the bounds of an array of %d elements", value.value, limit.value);
		warn(token, UNCHECKED_BOUNDS, "the index %d is out of the bounds of an array of %d elements", value.value, limit.value);
		return;
	}
	if (unsafe) return;
	long check = self.checks++;
	String inside = self.def("icmp %s %s %s, %s", inclusive ? "ule" : "ult", self.word_type, self.word(value), self.word(limit));
	self.ins("br i1 %s, label %%C%d, label %%X%d", inside, check, check);
	self.body.appendf("X%d:\n", check);
	self.out_of_bounds(range.len ? range : (Cell[]){ value }, limit, token);
	self.body.appendf("  unreachable\nC%d:\n", check);
}

<*
 Stops the program: with the place and the values when the standard library has the function for it, else on
 an invalid instruction, as without a system.
*>
fn void Lowerer.out_of_bounds(&self, Cell[] values, Cell limit, Token* token)
{
	Function* stop = self.unit.program.find(values.len == 1 ? "std::crt::index_out_of_bounds" : "std::crt::range_out_of_bounds");
	if (!stop)
	{
		self.unit.declare("declare void @llvm.trap()");
		self.ins("call void @llvm.trap()");
		return;
	}
	Cell[] arguments = mem::talloc_array(Cell, values.len + 2);
	arguments[0] = self.text_cell(place_of(token), token);
	foreach (i, value : values) arguments[1 + i] = cast_cell(self, value, INT, self.bits);
	arguments[^1] = cast_cell(self, limit, UINT, self.bits);
	self.emit_call(stop, arguments, token);
}

fn Cell Lowerer.element(&self, Cell data, Cell index, Token* token)
{
	long size = data.type.pointee().bytes(self.bits / 8);
	if (index.known) return { data.type, 0, false, token, self.address(data.ir, index.value * size), {} };
	String offset = self.def("mul %s %s, %d", self.word_type, self.word(index), size);
	return { data.type, 0, false, token, self.def("getelementptr i8, ptr %s, %s %s", data.ir, self.word_type, offset), {} };
}

fn void Lowerer.index(&self, Op* op)
{
	if (self.call_at(op)) return;
	Cell index = self.pop_cell(op);
	if (!index.type.base().is_int()) fail(op.token, INDEX_TYPE, "the index of `at` must be an integer but it is a `%s`", index.type.label());
	// The error is about `at`, not the `end` of its block.
	Op access = *op;
	if (self.unit.program.ops[op.operand].kind == AT_OPEN) access.token = self.unit.program.ops[op.operand].token;
	Cell length;
	Cell data = self.pop_view(&access, &length);
	self.check_bounds(index, length, false, op.token);
	self.stack.push(self.element(data, index, op.token));
}

fn void Lowerer.range(&self, Op* op)
{
	Cell length;
	Cell data = self.pop_view(op, &length);
	foreach (i : op.indices) self.read(self.element(data, known_cell(INT, i, op.token, self.bits), op.token), op.token);
}

<*
 A bound of `view`: counted from the end when it is negative.
*>
fn Cell Lowerer.bound(&self, Cell value, Cell length, Token* token)
{
	if (!value.type.base().is_int()) fail(token, INDEX_TYPE, "the bounds of `view` must be integers but one is a `%s`", value.type.label());
	if (value.known && length.known) return known_cell(INT, value.value < 0 ? value.value + length.value : value.value, token, self.bits);
	if (value.known && value.value >= 0) return value;
	String number = self.word(value);
	String negative = self.def("icmp slt %s %s, 0", self.word_type, number);
	String shifted = self.def("add %s %s, %s", self.word_type, number, self.word(length));
	return { INT, 0, false, token, self.def("select i1 %s, %s %s, %s %s", negative, self.word_type, shifted, self.word_type, number), {} };
}

fn void Lowerer.view(&self, Op* op)
{
	Cell high = (op.operand & 2) ? self.pop_cell(op) : {};
	Cell low = (op.operand & 1) ? self.pop_cell(op) : known_cell(INT, 0, op.token, self.bits);
	DataType type = self.stack.len() ? self.stack[self.stack.len() - 1].type : NO_TYPE;
	Cell length;
	Cell data = self.pop_view(op, &length);
	if (!(op.operand & 2)) high = length;
	low = self.bound(low, length, op.token);
	high = self.bound(high, length, op.token);
	// Each check gives both bounds to the message.
	Cell[2] range = { low, high };
	self.check_bounds(low, length, true, op.token, &range);
	self.check_bounds(high, length, true, op.token, &range);
	Cell[] parts = mem::talloc_array(Cell, 2);
	if (low.known && high.known)
	{
		parts[0] = known_cell(UINT, math::max(high.value - low.value, 0L), op.token, self.bits);
	}
	else
	{
		String l = self.word(low);
		String h = self.word(high);
		String empty = self.def("icmp ule %s %s, %s", self.word_type, h, l);
		String difference = self.def("sub %s %s, %s", self.word_type, h, l);
		parts[0] = { UINT, 0, false, op.token, self.def("select i1 %s, %s 0, %s %s", empty, self.word_type, self.word_type, difference), {} };
	}
	parts[1] = self.element(data, low, op.token);
	self.stack.push(struct_cell(type, parts, op.token));
}

<*
 An array member reached through its address becomes a view of it.
*>
fn void Lowerer.slice(&self, Op* op)
{
	Cell pointer = self.pop_cell(op);
	Cell[] parts = mem::talloc_array(Cell, 2);
	parts[0] = known_cell(UINT, op.operand, op.token, self.bits);
	parts[1] = { pointer_to(op.type.pointee()), 0, false, op.token, pointer.ir, {} };
	self.stack.push(struct_cell(op.type, parts, op.token));
}

fn Token* Parser.renamed(&self, Token* token, String text)
{
	Token* copy = mem::tnew(Token, *token);
	copy.text = text;
	return copy;
}

<*
 The parts of `[ a : b : c ]`, each one a list of tokens, empty when the part is omitted.
*>
fn Parts Parser.bracket(&self, Token* word)
{
	Token* open = self.expect(word, WORD, "`[`");
	if (open.text != "[") bad_range(open, string::tformat("expected `[` after `%s` but found `%s`", word.text, open.text));
	Parts parts;
	parts.push({});
	int depth;
	while (true)
	{
		Token*? popped = self.next();
		if (catch popped) bad_range(open, "expected `]` at the end of the range");
		Token* token = popped;
		if (token.kind == WORD && token.text == "[") depth++;
		if (token.kind == WORD && token.text == "]" && depth-- == 0) break;
		if (token.kind == WORD && token.text == ":" && depth == 0)
		{
			if (parts.len() == 3) bad_range(token, "a range has at most three parts");
			parts.push({});
			continue;
		}
		parts[parts.len() - 1].push(token);
	}
	if (parts.len() == 1) bad_range(open, "a range needs a `:`");
	return parts;
}

fn long? Parser.part_value(&self, TokenList* part, Token* origin)
{
	if (part.len() == 0) return NO_ENUM_VALUE~;
	part.push(mem::tnew(Token, { .kind = KEYWORD, .keyword = END, .text = "end", .loc = origin.loc }));
	self.push_buffer(part.array_view());
	Cell value = self.eval(origin);
	if (!value.type.base().is_int()) fail(origin, INDEX_TYPE, "the bounds of `range` must be integers but one is a `%s`", value.type.label());
	return value.value;
}

fn void Parser.compile_part(&self, TokenList* part, Token* origin)
{
	Token* sentinel = mem::tnew(Token, { .kind = WORD, .text = "]", .loc = origin.loc });
	part.push(sentinel);
	self.push_buffer(part.array_view());
	while (true)
	{
		Token* token = self.next()!!;
		if (token == sentinel) return;
		self.parse(token);
	}
}

fn long Parser.normalize_bound(&self, long value, long length, Token* token)
{
	long bound = value < 0 ? value + length : value;
	if (bound < 0 || bound > length) out_of_bounds(token, "the bound %d is out of the bounds of an array of %d elements", value, length);
	return bound;
}

<*
 The elements of `range [ start : stop : step ]`, as in Python, except that a bound out of the array is an error.
*>
fn List{long} Parser.range_indices(&self, Parts* parts, long length, Token* token)
{
	long step = 1;
	if (parts.len() == 3)
	{
		if (try value = self.part_value(&(*parts)[2], token)) step = value;
		if (step == 0) bad_range(token, "the step of a range cannot be 0");
	}
	long start = step > 0 ? 0 : length - 1;
	long stop = step > 0 ? length : -1;
	if (try value = self.part_value(&(*parts)[0], token)) start = self.normalize_bound(value, length, token);
	if (try value = self.part_value(&(*parts)[1], token)) stop = self.normalize_bound(value, length, token);
	if (step < 0 && start >= length && length > 0) out_of_bounds(token, "the start of a reversed range must be an element of the array");
	List{long} indices;
	for (long i = start; step > 0 ? i < stop : i > stop; i += step) indices.push(i);
	return indices;
}

<*
 The length of the array that `text` designates, when the compiler knows it.
*>
fn long Parser.static_length(&self, Token* token, String text)
{
	sz dot = -1;
	foreach (i, c : text) if (c == '.')
	{
		dot = i;
		break;
	}
	Symbol* base = self.place(dot < 0 ? text : text[:dot]);
	if (!base || !base.declared) return -1;
	if (dot < 0) return base.kind == MEMORY && base.declared.type.is_slice() ? base.size : -1;
	DataType owner = base.declared.type;
	if (owner.is_typed_pointer()) owner = owner.pointee();
	if (!owner.has_fields() || owner.is_slice()) return -1;
	Access access = self.resolve(token, text[:dot], owner, text[dot + 1..]);
	return access.type.is_array() ? access.type.info().count : -1;
}

fn Symbol* Parser.place(&self, String name)
{
	if (try local = self.locals.get_ref(name)) return local.kind == BINDING || local.kind == MEMORY ? local : null;
	if (try global = self.lookup(name)) return global.kind == MEMORY ? global : null;
	return null;
}

<*
 `a.*` pushes every element of an array, `a.range [ ... ]` some of them, `a.view [ ... ]` a view of a part of it.
*>
fn bool Parser.array_suffix(&self, Token* token)
{
	String text = token.text;
	String suffix;
	foreach (String candidate : { ".*", ".range", ".view" }) if (text.len > candidate.len && text.ends_with(candidate)) suffix = candidate;
	if (!suffix.len) return false;
	String designator = text[:text.len - suffix.len];
	sz dot = -1;
	foreach (i, c : designator) if (c == '.')
	{
		dot = i;
		break;
	}
	if (!self.place(dot < 0 ? designator : designator[:dot])) return false;
	self.word(self.renamed(token, designator));
	if (suffix == ".view")
	{
		Parts parts = self.bracket(token);
		if (parts.len() == 3) bad_range(token, "a view has no step, use `range`");
		long present;
		foreach (i, &part : parts)
		{
			if (part.len() == 0) continue;
			self.compile_part(part, token);
			present |= 1L << i;
		}
		self.program.ops.push({ .kind = VIEW, .token = token, .operand = present });
		return true;
	}
	long length = self.static_length(token, designator);
	if (length < 0)
	{
		report(token, UNKNOWN_LENGTH, "`%s` needs an array whose length is known at compile time", suffix == ".*" ? suffix : suffix[1..]);
		help("the number of values that it pushes must be known: use `view` or `at` on this array");
		abort_compilation();
	}
	List{long} indices;
	if (suffix == ".*")
	{
		for (long i = 0; i < length; i++) indices.push(i);
	}
	else
	{
		Parts parts = self.bracket(token);
		indices = self.range_indices(&parts, length, token);
	}
	if (indices.len() > MAX_FLAT_ARRAY) fail(token, ARRAY_LIMIT, "`%s` pushes at most %d elements", designator, MAX_FLAT_ARRAY);
	self.program.ops.push({ .kind = RANGE, .token = token, .indices = indices.array_view() });
	return true;
}

<*
 `at <array> <index> end` pushes the address of an element, checked against the bounds of the array, or calls
 the `operator at` of the program that takes what the block leaves on the stack.
*>
fn void Parser.at(&self, Token* keyword)
{
	Token* array = self.expect(keyword, WORD, "array");
	self.blocks.push(self.here());
	self.emit(AT_OPEN, keyword);
	self.word(array);
}
