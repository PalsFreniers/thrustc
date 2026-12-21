module thrust;
import std::collections, std::io::file, std::io::path, std::math, std::os;

<*
 A member was asked of something that has none.
*>
fn void no_members(Token* token, String message) @noreturn
{
	report(token, NO_MEMBERS, "%s", message);
	help("members exist on structs and unions, on a `ptr` to one, and on an `alloc` of one");
	abort_compilation();
}

fn long Parser.offset_of(&self, Token* keyword)
{
	Symbol* type = self.type_named(self.expect(keyword, WORD, "struct name"));
	if (!type.type.has_fields()) no_members(keyword, string::tformat("`offsetof` needs a struct or a union, `%s` has no members", type.name));
	Token* name = self.expect(keyword, WORD, "member name");
	String first = name.text.tsplit(".")[0];
	// A member of a pack, `items.0`, has a dot in its name.
	foreach (field : type.fields) if (field.name == first || name.text == field.name || name.text.starts_with(string::tformat("%s.", field.name)))
	{
		Access access = self.resolve(name, type.name, type.type, name.text, "type");
		if (access.hops.len())
		{
			report(name, OFFSETOF_POINTER, "`offsetof` cannot follow the pointer in `%s`", name.text);
			help("the offset is only known inside one struct: take the offset of the pointer, then of the member in the struct it points to");
			abort_compilation();
		}
		return access.offset;
	}
	report(name, UNKNOWN_MEMBER, "`%s` has no member `%s`", type.name, name.text);
	List{String} members;
	members.tinit();
	foreach (field : type.fields) members.push(field.name);
	suggest(first, members.array_view());
	abort_compilation();
}

fn long align_up(long value, long alignment) => alignment <= 1 ? value : (value + alignment - 1) / alignment * alignment;

struct Evaluation
{
	List{Step} steps;
	bool       deferrable;
	bool       deferred;
	bool       stateful;
}

fn void Parser.put(&self, Stack* stack, Cell cell)
{
	if (self.evaluation) self.evaluation.steps.push({ .kind = VALUE, .cell = cell });
	stack.push(cell);
}

fn void Parser.run(&self, Stack* stack, Intrinsic op, Token* token, DataType target = NO_TYPE)
{
	self.reject_operator(stack, op, token);
	if (self.evaluation) self.evaluation.steps.push({ .kind = APPLY, .intrinsic = op, .token = token, .type = target });
	apply(stack, op, token, self.bits, null, target);
}

<*
 Evaluates a compile time expression up to its `end`. With an `evaluation`, the steps are
 recorded and a question about an `any` binding defers the expression instead of failing.
*>
fn Cell Parser.eval(&self, Token* origin, Evaluation* evaluation = null)
{
	Evaluation* saved = self.evaluation;
	self.evaluation = evaluation;
	defer self.evaluation = saved;
	Stack stack;
	while (true)
	{
		Token*? popped = self.next();
		if (catch popped) unclosed_definition(origin, "expected `end` after the compile time expression");
		Token* token = popped;
		switch (token.kind)
		{
			case INT: case CHAR: self.put(&stack, literal_cell(token.number, token, self.bits));
			case FLOAT: self.put(&stack, known_cell(FLOAT64, token.number, token, self.bits));
			case STR:       self.put(&stack, string_cell(token.str, token));
			case WORD:      self.eval_word(token, &stack);
			case KEYWORD:
				if (token.keyword == END)
				{
					if (stack.len() != 1)
					{
						report(token, COMPILE_TIME_VALUES, "a compile time expression must leave exactly one value, found %d", stack.len());
						help("combine the values with operators, or drop the extra ones with `_`");
						abort_compilation();
					}
					return stack[0];
				}
				self.eval_keyword(token, &stack);
			default:
				not_compile_time(token, string::tformat("%s is not supported in compile time expressions", token.kind.label));
		}
	}
}

fn void not_compile_time(Token* token, String message) @noreturn
{
	report(token, NOT_COMPILE_TIME, "%s", message);
	help("a compile time expression uses literals, constants, enumerators, stack words, operators, casts and layout queries");
	abort_compilation();
}

fn void bad_offset(Token* token, String message) @noreturn
{
	report(token, OFFSET_ARGUMENT, "%s", message);
	help("`offset` takes a known `int`, the step, such as `8 offset`");
	abort_compilation();
}

fn void no_type(Token* name, String message) @noreturn
{
	report(name, NO_TYPE, "%s", message);
	help("`istype` asks about constants, allocs, parameters and bindings");
	abort_compilation();
}

fn void Parser.eval_word(&self, Token* token, Stack* stack)
{
	if (token.text.starts_with("@"))
	{
		DataType type = self.cast_type(token);
		if (type.info().symbol && type.info().symbol.model) fail(token, NOT_COMPILE_TIME, "`%s` makes a value of a model while the program runs, not while compiling", token.text);
		return self.run(stack, CAST, token, type);
	}
	if (try intrinsic = find_intrinsic(token.text)) return self.run(stack, intrinsic, token);
	Symbol*? symbol = self.lookup(token.text);
	if (catch symbol)
	{
		Cell? enumerator = self.enumerator_cell(token);
		// `a.items.1`, `s.x`: what an alloc or a binding holds is only known while the program runs.
		sz? dot = token.text.index_of_char('.');
		if (catch enumerator) if (try dot) if (dot > 0 && self.place(token.text[:dot]))
		{
			not_compile_time(token, string::tformat("`%s` reads the memory of `%s` while the program runs, it is not known while compiling", token.text, token.text[:dot]));
		}
		if (catch enumerator) self.unknown_word(token, "compile time word");
		return self.put(stack, enumerator);
	}
	self.refer(token, symbol);
	switch (symbol.kind)
	{
		case MACRO:    self.expand(token, symbol);
		case CONST:
			self.deprecation(token, symbol);
			self.put(stack, symbol.type == STRING ? string_cell(symbol.text, token) : known_cell(symbol.type, symbol.value, token, self.bits));
		case FUNCTION: not_compile_time(token, string::tformat("function `%s` cannot be interpreted at compile time", token.text));
		case PACK:     pack_alone(token, token.text, symbol);
		default:       self.unknown_word(token, "compile time word");
	}
}

fn void Parser.eval_keyword(&self, Token* token, Stack* stack)
{
	switch (token.keyword)
	{
		case TRUE:     self.put(stack, known_cell(BOOL, 1, token, self.bits));
		case FALSE:    self.put(stack, known_cell(BOOL, 0, token, self.bits));
		case NULL:     self.put(stack, known_cell(PTR, 0, token, self.bits));
		case SIZEOF:   self.put(stack, known_cell(INT, self.type_expr(self.expect_type(token)).size, token, self.bits));
		case ALIGNOF:  self.put(stack, known_cell(INT, self.type_expr(self.expect_type(token)).align, token, self.bits));
		case TYPEID:   self.put(stack, known_cell(int_type(64, false, self.bits), type_id(self.type_expr(self.expect_type(token)).type), token, self.bits));
		case OFFSETOF: self.put(stack, known_cell(INT, self.offset_of(token), token, self.bits));
		case ISTYPE:   self.istype_value(token, stack);
		case COUNTOF:  self.put(stack, known_cell(INT, self.countof(token), token, self.bits));
		case RESET:
			if (self.evaluation) self.evaluation.stateful = true;
			stack.push(known_cell(INT, self.iota, token, self.bits));
			self.iota = 0;
		case OFFSET:
			if (self.evaluation) self.evaluation.stateful = true;
			Cell? step = stack.pop();
			if (catch step) missing_values(token, "not enough arguments for the `offset` keyword");
			if (!step.known) bad_offset(token, "`offset` needs a value known while parsing");
			if (step.type != INT) bad_offset(token, string::tformat("the step of `offset` must be an `int` but it is %s `%s`", article(step.type.label()), step.type.label()));
			stack.push(known_cell(INT, self.iota, token, self.bits));
			self.iota += step.value;
		default:
			not_compile_time(token, string::tformat("keyword `%s` is not supported in compile time expressions", token.text));
	}
}

<*
 `alloc <type> <name> [<count>] end` reserves `count` elements of `type` and pushes their address as a
 `ptr <type>`. `any` has no type: the name is a plain `ptr` and the size is in bytes.
*>
fn void Parser.alloc(&self, Token* keyword)
{
	Token* type_token = self.expect_type(keyword);
	Symbol* element = type_token.text == "any" ? null : self.type_expr(type_token);
	Token* name = self.expect(type_token, WORD, "alloc name");
	long count = 1;
	Token*? following = self.next();
	if (catch following) unclosed_definition(name, "expected `end` at the end of the alloc");
	if (following.kind == KEYWORD && following.keyword == END)
	{
		if (!element)
		{
			report(name, ALLOC_SIZE, "`alloc any` needs a size in bytes");
			help("write the size before `end`: `alloc any %s 64 end`", name.text);
			abort_compilation();
		}
	}
	else
	{
		self.unread(following);
		count = self.size_expr(name, 1);
	}
	bool local = self.current != null;
	self.check_new(name, local);
	long bytes = element ? count * element.size : count;
	long alignment = element ? math::min(element.align, MEMORY_ALIGNMENT) : 1;
	Symbol symbol = { .kind = MEMORY, .token = name, .size = count };
	if (element) symbol.declared = count > 1 ? self.slice_symbol(element) : self.symbol_of(pointer_to(element.type));
	if (local)
	{
		self.frame = align_up(self.frame, alignment);
		self.current.locals.push({ name.text, name, self.frame, bytes, element && count == 1 ? element : null });
		symbol.value = self.frame;
		self.frame += bytes;
		self.locals.set(name.text, symbol);
	}
	else
	{
		self.program.memory = align_up(self.program.memory, alignment);
		String full = self.qualified(name.text);
		self.program.globals.push({ full, name, self.program.memory, bytes, element && count == 1 ? element : null });
		symbol.value = self.program.memory;
		self.program.memory += bytes;
		self.declare(full, symbol);
	}
}

fn void Parser.constant(&self, Token* keyword)
{
	Pending pending = self.take_pending();
	self.reject_pragmas(&pending, keyword, false, false);
	self.top_level(keyword);
	Token* name = self.expect(keyword, WORD, "constant name");
	self.check_new(name);
	Cell value = self.eval(name);
	String full = self.qualified(name.text);
	if (value.type != STRING) self.program.constants.push({ full, name, value.type, value.value });
	self.declare(full, {
		.kind = CONST, .token = name, .type = value.type, .value = value.value,
		.text = value.text(), .deprecated = pending.deprecated,
	});
}

fn void Parser.static_assert(&self, Token* keyword)
{
	Token* message = self.expect(keyword, STR, "assertion message");
	Evaluation evaluation = { .deferrable = self.current != null };
	Cell condition = self.eval(message, &evaluation);
	if (condition.type != BOOL) fail(keyword, ASSERT_CONDITION, "the condition of `static_assert` must be a `bool` but it is %s `%s`", article(condition.type.label()), condition.type.label());
	if (evaluation.deferred)
	{
		if (evaluation.stateful)
		{
			report(keyword, STATEFUL_ASSERTION, "`offset` and `reset` cannot be used in an assertion about the type of an `any` binding");
			help("the assertion is checked later, when the type is known, and the offsets would change by then: put `offset` and `reset` in another assertion");
			abort_compilation();
		}
		self.program.ops.push({ .kind = STATIC_ASSERT, .token = keyword, .text = message.str, .steps = evaluation.steps.array_view() });
		return;
	}
	if (condition.value == 0) fail(keyword, ASSERTION_FAILED, "static assertion failed: %s", message.str);
}

struct Subject
{
	Symbol* declared;
	long    binding;
}

fn Symbol* Parser.builtin(&self, DataType type) => self.symbol_of(type);

fn Subject Parser.subject_of(&self, Token* name)
{
	if (@ok(find_intrinsic(name.text))) no_type(name, string::tformat("`%s` is an intrinsic and has no type", name.text));
	if (try local = self.locals.get_ref(name.text))
	{
		self.refer(name, local);
		if (local.kind == BINDING) return { local.declared, local.value };
		return { local.declared ?: self.builtin(PTR), NO_ADDR };
	}
	Symbol*? symbol = self.lookup(name.text);
	if (catch symbol)
	{
		Cell? enumerator = self.enumerator_cell(name);
		if (catch enumerator) self.unknown_word(name);
		return { self.symbol_of(enumerator.type), NO_ADDR };
	}
	self.refer(name, symbol);
	switch (symbol.kind)
	{
		case CONST:
			return { self.builtin(symbol.type == STRING ? STR_TYPE : symbol.type), NO_ADDR };
		case MEMORY: return { symbol.declared ?: self.builtin(PTR), NO_ADDR };
		default:     no_type(name, string::tformat("`%s` is %s %s and has no type", name.text, article(symbol.kind.label), symbol.kind.label));
	}
}

<*
 `istype <name> <type>` in code: the answer may depend on the types inferred for `any`
 bindings, so it is decided when the function is lowered.
*>
fn void Parser.istype(&self, Token* keyword)
{
	Token* subject = self.expect(keyword, WORD, "identifier");
	Symbol* query = self.type_expr(self.expect_type(subject));
	Subject found = self.subject_of(subject);
	self.program.ops.push({ .kind = TYPEIS, .token = subject, .operand = found.binding, .symbol = query, .subject = found.declared });
}

<*
 `istype` in a compile time expression. A type that depends on an `any` binding is only known
 when the function is lowered, which only an assertion can wait for.
*>
fn void Parser.istype_value(&self, Token* keyword, Stack* stack)
{
	Token* subject = self.expect(keyword, WORD, "identifier");
	Symbol* query = self.type_expr(self.expect_type(subject));
	Subject found = self.subject_of(subject);
	if (!found.declared)
	{
		Evaluation* evaluation = self.evaluation;
		if (!evaluation || !evaluation.deferrable)
		{
			report(subject, LATE_TYPE, "the type of `%s` is only known when the function is compiled", subject.text);
			help("only `static_assert` and the code of the function can ask for it, with `istype`");
			abort_compilation();
		}
		evaluation.deferred = true;
		evaluation.steps.push({ .kind = QUERY, .token = subject, .binding = found.binding, .query = query });
		stack.push({ BOOL, 0, false, subject, "", 0 });
		return;
	}
	TypeList types;
	foreach (member : found.declared.members) types.push(member.type);
	self.put(stack, known_cell(BOOL, (long)type_matches(&types, found.declared.name, query, subject), subject, self.bits));
}

fn bool type_matches(TypeList* subject, String subject_name, Symbol* query, Token* token)
{
	if (subject.len() != query.members.len()) return false;
	foreach (i, member : query.members) if (member.type != (*subject)[i]) return false;
	if (subject_name != query.name) warn(token, SAME_TYPE, "`%s` and `%s` are different names for the same type and are treated as equal", subject_name, query.name);
	return true;
}

fn long Symbol.cells(&self) => self.declared ? self.declared.members.len() : 1;

fn void Parser.push_binding(&self, Token* token, Symbol* binding, long first, long count, uint group = 0)
{
	self.program.ops.push({ .kind = PUSH_BINDING, .token = token, .operand = binding.value, .depth = first, .count = count, .group = group });
}

<*
 Where a member path leads: the offset of the member and its type, once the pointers met
 along the path (`hops`, followed like `->` in C) are loaded.
*>
struct Access
{
	long         offset;
	DataType     type;
	List{Hop}    hops;
	bool         memory;
	long         length;   // `vals.len` of an array member: its known length, at least 1, read from no memory.
	bool         address;  // `vals.data` of an array member: the address of its first element.
}

<*
 A pointer that a path follows, at `offset` from the address before it, or a view that it indexes, `v.items.2`.
*>
struct Hop
{
	DataType type;
	long     offset;
	long     index;  // Of a view, the element reached.
}

fn bool is_index(String text)
{
	if (!text.len) return false;
	foreach (c : text) if (!c.is_digit()) return false;
	return true;
}

fn void array_parts(Token* token, String walked) @noreturn
{
	report(token, ARRAY_MEMBERS, "the array `%s` only has `len`, `data` and its elements `items.N`", walked);
	help("an element is `items` then its index, written as a number: `%s.items.0`; use `at` for an index computed while running", walked);
	abort_compilation();
}

fn Access Parser.resolve(&self, Token* token, String owner, DataType base, String path, String what = "binding")
{
	Access access = { .memory = base.is_union() };
	DataType current = base;
	long offset;
	String walked;
	String[] parts = path.tsplit(".");
	for (sz k = 0; k < parts.len; k++)
	{
		String part = parts[k];
		Field* found;
		Field element;
		bool last = k + 1 == parts.len;
		if (current.is_array() || current.is_slice())
		{
			// An array has `len`, `data` and `items.N`; a view also has `len` and `data` as its members.
			if (current.is_array() && last && (part == "len" || part == "data"))
			{
				walked = walked.len ? string::tformat("%s.%s", walked, part) : part;
				access.offset = offset;
				access.type = part == "len" ? UINT : current.info().pointee;
				if (part == "len") access.length = current.info().count;
				access.address = part == "data";
				break;
			}
			if (part == "items" && !last && is_index(parts[k + 1]))
			{
				long index = parts[k + 1].to_long()!!;
				part = string::tformat("items.%s", parts[++k]);
				if (current.is_slice())
				{
					// The element of a view is reached while running, as by `at`.
					access.hops.push({ current, offset, index });
					element = { part, current.info().symbol.fields[1].type.pointee(), 0, null };
					offset = 0;
				}
				else
				{
					long count = current.info().count;
					if (index >= count)
					{
						// As `at`: `--unsafe-arrays` makes it a warning, and the element is read past the end.
						if (!self.options.unsafe_arrays) out_of_bounds(token, "the index %d is out of the bounds of an array of %d elements", index, count);
						warn(token, UNCHECKED_BOUNDS, "the index %d is out of the bounds of an array of %d elements", index, count);
						element = { part, current.info().pointee, index * current.info().pointee.bytes(self.bytes), null };
					}
					else
					{
						element = current.info().symbol.fields[index];
						element.name = part;
					}
				}
				found = &element;
			}
			else if (current.is_array() || (part != "len" && part != "data"))
			{
				array_parts(token, walked.len ? walked : owner);
			}
		}
		if (!found) foreach (&field : current.info().symbol.fields) if (field.name == part) found = field;
		// The members of a pack, `T... items`, are named `items.0`, `items.1`…
		if (!found && k + 1 < parts.len)
		{
			String joined = string::tformat("%s.%s", part, parts[k + 1]);
			foreach (&field : current.info().symbol.fields) if (field.name == joined) found = field;
			if (found)
			{
				part = joined;
				k++;
			}
		}
		walked = walked.len ? string::tformat("%s.%s", walked, part) : part;
		if (!found)
		{
			report(token, UNKNOWN_MEMBER, "%s `%s` has no member `%s`", what, owner, walked);
			List{String} members;
			members.tinit();
			foreach (field : current.info().symbol.fields) members.push(field.name);
			if (@ok(closest(part, members.array_view())))
			{
				suggest(part, members.array_view());
			}
			else if (members.len() <= 8)
			{
				// Nothing close: the few members that there are.
				DString listed;
				listed.tinit();
				foreach (i, name : members) listed.appendf(i == 0 ? "`%s`" : i + 1 == members.len() ? " and `%s`" : ", `%s`", name);
				help("the members of `%s` are %s", current.label(), listed.str_view());
			}
			abort_compilation();
		}
		// The path ends the text of the token: each part is found from the end.
		self.refer_field(token, current.info().symbol, found, (sz)token.text.len - path.len + walked.len - part.len, part.len);
		access.offset = offset + found.offset;
		access.type = found.type;
		if (walked.len == path.len) break;
		if (found.type.has_fields())
		{
			if (found.type.is_union() && access.hops.len() == 0) access.memory = true;
			current = found.type;
			offset += found.offset;
		}
		else if (found.type.is_typed_pointer() && found.type.pointee().has_fields() && !found.type.pointee().is_array())
		{
			access.hops.push({ found.type, offset + found.offset, 0 });
			current = found.type.pointee();
			offset = 0;
		}
		else
		{
			no_members(token, string::tformat("member `%s` of %s `%s` has no members", walked, what, owner));
		}
	}
	if (access.type.is_array() && access.hops.len() == 0 && !access.length && !access.address) access.memory = true;
	return access;
}

fn void Parser.emit_memory(&self, OpKind kind, Token* token, long offset, DataType type, String global = "")
{
	self.program.ops.push({ .kind = kind, .token = token, .operand = offset, .type = type, .text = global });
}

fn void Parser.push_memory(&self, Token* token, Symbol* memory, OpKind kind)
{
	Symbol* declared = memory.declared;
	if (declared && declared.type.is_slice())
	{
		self.emit_push(token, UINT, memory.size);
		self.emit_memory(kind, token, memory.value, declared.fields[1].type);
		return;
	}
	self.emit_memory(kind, token, memory.value, declared ? declared.type : PTR, memory.global);
}

<*
 The end of a member path, once the address of the struct or of the union is on the stack.
 An array member gives a view of it.
*>
fn void Parser.finish_member(&self, Token* token, Access* access, bool address, long skip)
{
	self.hops(token, access, skip);
	if (access.length)
	{
		if (address) not_writable(token);
		self.program.ops.push({ .kind = INTRINSIC, .token = token, .intrinsic = DROP });
		self.emit_push(token, UINT, access.length);
		return;
	}
	if (access.address)
	{
		if (address) not_writable(token);
		address = true;
	}
	if (access.type.is_array())
	{
		self.emit_memory(MEMBER_ADDR, token, access.offset, pointer_to(access.type.pointee()));
		self.program.ops.push({ .kind = SLICE, .token = token, .operand = access.type.info().count, .type = pointer_to(access.type.pointee()) });
		return;
	}
	self.emit_memory(address ? MEMBER_ADDR : MEMBER, token, access.offset, address ? pointer_to(access.type) : access.type);
}

<*
 Follows the hops of `access` from the address on the stack, the first `skip` being there already: a pointer is
 read, a view is indexed as by `at`.
*>
fn void Parser.hops(&self, Token* token, Access* access, long skip)
{
	foreach (i, hop : access.hops)
	{
		if (i >= skip) self.emit_memory(MEMBER, token, hop.offset, hop.type);
		if (!hop.type.is_slice()) continue;
		self.emit_push(token, INT, hop.index);
		self.emit(INDEX, token);
	}
}

fn void not_writable(Token* token) @noreturn
{
	report(token, ARRAY_MEMBERS, "`len` and `data` of an array are values: they cannot be written and have no address");
	help("an element has an address: write `items.0` after the array instead of `len` or `data`");
	abort_compilation();
}

<*
 `s.x` on a struct or a union bound by value, `p.x` and `p.next.x` through a `ptr S`, and `a.x` on an alloc:
 the value of the member, or its address with `address`. A value goes through memory when the path reads
 a union or an array, which needs the bytes.
*>
fn bool Parser.member(&self, Token* token, String text, bool address)
{
	sz dot = -1;
	foreach (i, c : text) if (c == '.')
	{
		dot = i;
		break;
	}
	if (dot <= 0) return false;
	String base = text[:dot];
	String path = text[dot + 1..];
	Symbol* place = self.place(base);
	if (!place) return false;
	self.refer(token, place, 0, base.len);
	Symbol* declared = place.declared;
	if (place.kind == MEMORY)
	{
		if (!declared) no_members(token, string::tformat("alloc `%s` has no type and no members", base));
		if (declared.type.is_slice())
		{
			if (path.starts_with("items."))
			{
				// As an array of its length, from the address of its first element.
				Symbol* array = self.array_symbol(self.symbol_of(declared.fields[1].type.pointee()), place.size);
				Access access = self.resolve(token, base, array.type, path, "alloc");
				self.emit_memory(self.locals.has_key(base) ? PUSH_LOCAL : PUSH_MEM, token, place.value, declared.fields[1].type);
				self.finish_member(token, &access, address, 0);
				return true;
			}
			if (path != "len" && path != "data") array_parts(token, base);
			if (address) not_writable(token);
			if (path == "len")
			{
				self.emit_push(token, UINT, place.size);
			}
			else
			{
				self.emit_memory(self.locals.has_key(base) ? PUSH_LOCAL : PUSH_MEM, token, place.value, declared.fields[1].type);
			}
			return true;
		}
		DataType pointee = declared.type.pointee();
		if (!pointee.has_fields()) no_members(token, string::tformat("alloc `%s` is not a struct or a union", base));
		self.push_memory(token, place, self.locals.has_key(base) ? PUSH_LOCAL : PUSH_MEM);
		Access access = self.resolve(token, base, pointee, path, "alloc");
		self.finish_member(token, &access, address, 0);
		return true;
	}
	bool pointer = declared && declared.type.is_typed_pointer() && declared.type.pointee().has_fields() && !declared.type.pointee().is_array();
	if (!declared || (!declared.type.has_fields() && !pointer)) no_members(token, string::tformat("binding `%s` is not a struct", base));
	Access access = self.resolve(token, base, pointer ? declared.type.pointee() : declared.type, path);
	if (!pointer && !address && !access.memory && !access.address)
	{
		long first = -1;
		long count;
		if (access.length)
		{
			self.emit_push(token, UINT, access.length);
			return true;
		}
		long start = access.hops.len() ? access.hops[0].offset : access.offset;
		long end = start + (access.hops.len() ? access.hops[0].type : access.type).bytes(self.bytes);
		foreach (i, member : declared.members)
		{
			if (member.offset < start || member.offset >= end) continue;
			if (first < 0) first = i;
			count++;
		}
		self.push_binding(token, place, first, count, access.hops.len() == 0 && access.type.is_struct() ? (uint)access.type + 1 : 0);
		if (access.hops.len()) self.finish_member(token, &access, false, 1);
		return true;
	}
	if (pointer)
	{
		self.push_binding(token, place, 0, 1);
	}
	else
	{
		self.emit_memory(PUSH_LOCAL, token, self.spill_slot(place), pointer_to(declared.type));
	}
	self.finish_member(token, &access, address, 0);
	return true;
}

fn bool opens_block(Keyword keyword)
{
	switch (keyword)
	{
		case IF: case WHILE: case MACRO: case MEMORY: case FUNCTION: case CONST: case STRUCT: case UNION: case ENUM: case OPERATOR: case AT: case EXTERN: case ASSERT: case LET: case PEEK: case DEFER: case TEST: case ASSERTION: case ASM: case VA_INIT: case MODEL: case EACH: return true;
		default: return false;
	}
}

fn void Parser.define_macro(&self, Token* keyword)
{
	Pending pending = self.take_pending();
	self.reject_pragmas(&pending, keyword, false, false);
	self.top_level(keyword);
	Token* name = self.expect(keyword, WORD, "macro name");
	self.check_new(name);
	Symbol definition = { .kind = MACRO, .token = name, .name = name.text, .deprecated = pending.deprecated };
	int depth;
	while (true)
	{
		Token*? popped = self.next();
		if (catch popped) unclosed_definition(name, "expected `end` at the end of the macro definition");
		Token* token = popped;
		if (token.kind == KEYWORD)
		{
			if (token.keyword == END)
			{
				if (depth == 0) break;
				depth--;
			}
			else if (opens_block(token.keyword))
			{
				depth++;
			}
		}
		definition.body.push(token);
	}
	self.declare(self.qualified(name.text), definition);
}

fn void Parser.struct_type(&self, Token* keyword)
{
	Pending pending = self.take_pending();
	self.reject_pragmas(&pending, keyword, false, false, true);
	self.top_level(keyword);
	Token* name = self.expect(keyword, WORD, "struct name");
	if (name.text.contains("[")) return self.generic_declaration(keyword, name, &pending);
	self.check_new(name);
	self.struct_members(name, self.qualified(name.text), &pending);
}

<*
 The members of the struct `text` up to `end`, `name` being where it is declared.
*>
fn void Parser.struct_members(&self, Token* name, String text, Pending* pending)
{
	Symbol* type = self.declare(text, { .kind = TYPE, .token = name, .is_struct = true, .align = 1 });
	type.type = structure_of(type);
	self.read_claims(text);
	// The size stays 0 until `end`: a member of size 0 is the struct itself.
	long size;
	while (true)
	{
		Token*? popped = self.next();
		if (catch popped) unclosed_definition(name, "expected `end` at the end of the struct definition");
		if (popped.kind == KEYWORD && popped.keyword == END) break;
		Token* member;
		Symbol* source = self.member_decl(popped, &member, "struct");
		foreach (existing : type.fields) if (existing.name == member.text) duplicate_member(member, "struct");
		long alignment = pending.pack ? math::min(source.align, (long)pending.pack) : source.align;
		long offset = align_up(size, alignment);
		type.fields.push({ member.text, source.type, offset, member });
		foreach (field : source.members) type.members.push({ source.is_struct ? string::tformat("%s.%s", member.text, field.name) : member.text, field.type, offset + field.offset });
		size = offset + source.size;
		type.align = math::max(type.align, alignment);
	}
	if (type.members.len() == 0) empty_aggregate(name, "struct");
	type.size = align_up(size, type.align);
}

<*
 `str` is a struct of the length and of the bytes, in the order of the stack.
*>
fn void Parser.define_str(&self, long word)
{
	DataType data = pointer_to(UINT8);
	List{Member} members;
	members.push({ "len", UINT, 0 });
	members.push({ "data", data, word });
	List{Field} fields;
	fields.push({ "len", UINT, 0, null });
	fields.push({ "data", data, word, null });
	self.symbols.set("str", { .kind = TYPE, .name = "str", .members = members, .fields = fields, .type = STR_TYPE, .size = 2 * word, .align = word, .is_struct = true });
	STR_TYPE.info().symbol = self.lookup("str")!!;
}

<*
 `type <source> as <name>` makes a type of its own, that only a cast converts to its source.
*>
fn void Parser.define_type(&self, Token* keyword)
{
	self.top_level(keyword);
	Symbol* source = self.type_expr(self.expect_type(keyword));
	Token* as_keyword = self.expect_as(keyword, "type");
	Token* name = self.expect(as_keyword, WORD, "type name");
	self.check_new(name);
	Symbol copy = *source;
	copy.token = name;
	String full = self.qualified(name.text);
	self.read_claims(full);
	if (source.is_struct)
	{
		Symbol* stored = self.declare(full, copy);
		stored.type = structure_of(stored);
		return;
	}
	copy.type = source.type.is_enum() ? enum_of(source.type.base(), full, source.type.is_flags()) : nominal_of(source.type, full);
	copy.members = {};
	copy.members.push({ "", copy.type, 0 });
	copy.fields = {};
	foreach (field : source.fields) copy.fields.push({ field.name, copy.type, field.offset, field.token });
	self.declare(full, copy);
}

fn Token* Parser.expect_as(&self, Token* keyword, String what)
{
	Token*? found = self.next();
	if (try found) if (found.kind == KEYWORD && found.keyword == AS) return found;
	if (catch found)
	{
		report(keyword, EXPECTED_AS, "expected keyword `as` but found nothing");
	}
	else
	{
		report(found, EXPECTED_AS, "expected keyword `as` but found `%s`", found.text);
	}
	help("write it as `%s <type> as <name>`", what);
	abort_compilation();
}

fn void Parser.define_alias(&self, Token* keyword)
{
	self.top_level(keyword);
	Symbol* source = self.type_expr(self.expect_type(keyword));
	Token* as_keyword = self.expect_as(keyword, "alias");
	Token* name = self.expect(as_keyword, WORD, "alias name");
	self.check_new(name);
	Symbol copy = *source;
	copy.token = name;
	self.declare(self.qualified(name.text), copy);
}

fn bool is_type_start(Token* token) => token.kind == WORD || (token.kind == KEYWORD && token.keyword == FUNCTION);

fn Token* Parser.expect_type(&self, Token* after)
{
	Token*? token = self.next();
	if (catch token) fail(after, EXPECTED_TYPE, "expected a type name but found nothing");
	if (!is_type_start(token))
	{
		report(token, EXPECTED_TYPE, "expected a type name but found %s", token.kind.label);
		help("write a type such as `int`, `ptr int` or the name of a struct");
		abort_compilation();
	}
	return token;
}

<*
 `fn <types> [-> <types>] end` is a pointer to a function, one cell whatever the cells of its parameters.
*>
fn void bad_function_type(Token* token, String message) @noreturn
{
	report(token, FUNCTION_TYPE_SYNTAX, "%s", message);
	help("a function type lists the parameter types, then `->` and the result types, then `end`: `fn int int -> int end`");
	abort_compilation();
}

fn Symbol* Parser.function_type(&self, Token* first)
{
	Signature signature;
	List{DataType}* side = &signature.ins;
	while (true)
	{
		Token*? popped = self.next();
		if (catch popped) unclosed_definition(first, "expected `end` at the end of the function type");
		Token* token = popped;
		if (token.kind == KEYWORD && token.keyword == END) break;
		if (token.kind == KEYWORD && token.keyword == ARROW)
		{
			if (side == &signature.outs) bad_function_type(token, "keyword `->` cannot be used multiple times in a function type");
			side = &signature.outs;
			continue;
		}
		if (!is_type_start(token)) bad_function_type(token, "only types, `->` and `end` are allowed in a function type");
		foreach (member : self.type_expr(token).members) side.push(member.type);
	}
	return self.symbol_of(function_type_of(&signature));
}

<*
 A type: a name, or `ptr` followed by the type that it points to. `ptr` followed by something
 that is not a type name is the untyped pointer.
*>
fn Symbol* Parser.type_expr(&self, Token* first)
{
	if (first.kind == KEYWORD && first.keyword == FUNCTION) return self.function_type(first);
	if (first.text == "array") return self.slice_symbol(self.type_expr(self.expect_type(first)));
	Symbol* symbol = self.type_named(first);
	if (first.text != "ptr") return symbol;
	Token*? next = self.next();
	if (catch next) return symbol;
	if (next.kind == KEYWORD && next.keyword == FUNCTION) return self.symbol_of(pointer_to(self.type_expr(next).type));
	Symbol*? pointee = next.kind == WORD ? self.lookup_type(next.text) : MISSING~;
	// `ptr Pair[int,int]` points to an instance, which may not exist yet.
	if (catch pointee) return next.kind == WORD && self.names_generic_type(next.text) ? self.symbol_of(pointer_to(self.type_expr(next).type)) : self.unread_type(next, symbol);
	if (pointee.kind != TYPE) return self.unread_type(next, symbol);
	return self.symbol_of(pointer_to(self.type_expr(next).type));
}

fn Symbol* Parser.unread_type(&self, Token* token, Symbol* symbol)
{
	self.unread(token);
	return symbol;
}

fn void Parser.unread(&self, Token* token)
{
	Token*[1] one = { token };
	self.push_buffer(one[..]);
}

<*
 The symbol that describes a type, typed pointers get theirs when they are first used.
*>
fn Symbol* Parser.symbol_of(&self, DataType type)
{
	if (type.is_struct()) return type.info().symbol;
	if (!type.is_typed_pointer() && !type.is_function()) return self.symbols.get_ref(type.label())!!;
	foreach (pointer : self.pointers) if (pointer.type == type) return pointer;
	Symbol* pointer = mem::tnew(Symbol, { .kind = TYPE, .name = type.label(), .type = type, .size = self.bytes, .align = self.bytes });
	pointer.members.push({ "", type, 0 });
	self.pointers.push(pointer);
	return pointer;
}

<*
 `@T` casts to the type `T`, `@ptr(T)` to a pointer to `T`.
*>
fn DataType Parser.cast_type(&self, Token* token)
{
	String name = token.text[1..];
	bool pointer = name.starts_with("ptr(") && name.ends_with(")");
	if (pointer) name = name[4..name.len - 2];
	Symbol*? symbol = self.generic_type(token, pointer ? 5 : 1, name) ?? self.lookup_type(name);
	if (catch symbol) self.unknown_type(token, name, " in the cast");
	self.refer(token, symbol, pointer ? 5 : 1, name.len);
	if (symbol.kind != TYPE) not_a_type(token, name, symbol);
	if (pointer) return pointer_to(symbol.type);
	if (symbol.is_struct && !symbol.model) bad_cast(token, "a struct cannot be cast", "a struct is several values, cast its members one by one");
	return symbol.type;
}

<*
 With `header`, also writes there the signature as the editor shows it, with the names of the parameters.
*>
fn Signature Parser.signature(&self, Keyword last, List{Param}* params, Token* name, DString* header = null)
{
	Signature signature;
	List{DataType}* side = &signature.ins;
	while (true)
	{
		Token*? popped = self.next();
		if (catch popped) fail(name, UNFINISHED_SIGNATURE, "the file ended inside the signature of `%s`, `%s` is missing", name.text, last.word);
		Token* token = popped;
		switch (is_type_start(token) ? TokenKind.WORD : token.kind)
		{
			case WORD:
				Symbol* type = self.type_expr(token);
				foreach (member : type.members)
				{
					side.push(member.type);
					(side == &signature.ins ? &signature.in_groups : &signature.out_groups).push(group_of(type));
				}
				if (header) header.appendf(" %s", type.type.label());
				if (side == &signature.ins)
				{
					Token* param = self.expect(token, WORD, "parameter name");
					params.push({ param, type });
					if (header) header.appendf(" %s", param.text);
				}
			case KEYWORD:
				if (token.keyword == last) return signature;
				if (token.keyword != ARROW) self.bad_signature(token, last, "unexpected keyword `%s` in function signature", token.text);
				if (side == &signature.outs) self.bad_signature(token, last, "keyword `->` cannot be used multiple times in a function signature");
				side = &signature.outs;
				if (header) header.append(" ->");
			default:
				self.bad_signature(token, last, "only parameters, `->` and `%s` are allowed in a function signature", last.word);
		}
	}
}

fn void Parser.bad_signature(&self, Token* token, Keyword last, String fmt, args...) @noreturn
{
	report(token, SIGNATURE_SYNTAX, fmt, ...args);
	help("a signature lists typed parameters, then `->` and the result types, then `%s`: `fn add int a int b -> int as`", last.word);
	abort_compilation();
}

fn Token* Parser.function_name(&self, Token* keyword, bool generic = false)
{
	self.top_level(keyword);
	Token* name = self.expect(keyword, WORD, "function name");
	// The type parameters of a generic function are checked by `generic_function`.
	if (generic && (name.text.contains("[") || @ok(method_colon(name.text)))) return name;
	foreach (c : name.text)
	{
		if (c.is_alnum() || c == '_') continue;
		report(name, FUNCTION_NAME, "function names can only contain letters, digits and `_`");
		char[] renamed = mem::talloc_array(char, name.text.len);
		foreach (i, d : name.text) renamed[i] = d.is_alnum() ? d : '_';
		help("rename it, for example `%s`", (String)renamed);
		abort_compilation();
	}
	self.check_new(name);
	return name;
}

<*
 The parameters are bindings that hold the values. A spill op after each one copies the value to the
 frame when `addrof` asks for its address, see `spill_slot`.
*>
fn void Parser.function(&self, Token* keyword)
{
	Pending pending = self.take_pending();
	Token* name = self.function_name(keyword, true);
	if (try colon = method_colon(name.text)) return self.method(keyword, name, colon, &pending);
	if (name.text.contains("["))
	{
		// An instance has no name of its own to export.
		self.reject_pragmas(&pending, keyword, false, true);
		return self.generic_declaration(keyword, name, &pending);
	}
	self.reject_pragmas(&pending, keyword, true, true);
	Function* function = self.open_function(keyword, name, &pending);
	List{Param} params;
	DString header;
	header.tinit();
	header.appendf("fn %s", function.name);
	function.signature = self.signature(AS, &params, name, &header);
	self.program.functions.push(function);
	self.declare(function.name, { .kind = FUNCTION, .token = name, .function = function, .text = header.str_view(), .deprecated = pending.deprecated });
	check_caller_place(function, &params);
	self.bind_parameters(function, &params);
}

<*
 `#pragma caller_place` needs a last parameter of type `str`, for the place of the call.
*>
fn void check_caller_place(Function* function, List{Param}* params)
{
	if (!function.caller_place) return;
	if (params.len() && (*params)[params.len() - 1].type.type == STR_TYPE) return;
	// Its calls are checked as those of a plain function, without a second error.
	function.caller_place = false;
	report(function.token, CALLER_PLACE_PARAMETER, "`#pragma caller_place` needs a last parameter of type `str` in `%s`", function.name);
	help("add the parameter that receives the place of the call: `str place`");
	abort_compilation();
}

<*
 The address of a function that receives the place of its calls would call it without one.
*>
fn void no_place_address(Token* name, Function* function)
{
	if (!function.caller_place) return;
	report(name, CALLER_PLACE_ADDRESS, "`%s` receives the place of its call and has no address", function.name);
	help("call it directly, or take the address of a function that calls it");
	abort_compilation();
}

fn Function* Parser.open_function(&self, Token* keyword, Token* name, Pending* pending)
{
	Function* function = mem::tnew(Function, {
		.token = name, .name = self.qualified(name.text),
		.internal = pending.internal, .export_name = pending.export_name, .inline_mode = pending.inline_mode,
		.caller_place = pending.caller_place, .noreturn = pending.noreturn,
	});
	self.start_function(keyword, function);
	return function;
}

fn void Parser.start_function(&self, Token* keyword, Function* function)
{
	function.is_private = self.privacy;
	function.library = self.in_library(function.token) || self.packages.has_key(function.token.loc.file);
	function.addr = self.here() + 1;
	self.emit(FUNCTION, keyword, function: function);
	self.blocks.push(self.here());
	self.emit(FRAME, function.token);
}

fn void Parser.bind_parameters(&self, Function* function, List{Param}* params)
{
	self.current = function;
	long above = function.signature.ins.len();
	foreach (param : *params)
	{
		self.check_new(param.name, true, true);
		if (self.locals.has_key(param.name.text)) duplicate(param.name, "parameter");
		long cells = param.type.members.len();
		above -= cells;
		Symbol symbol = { .kind = BINDING, .token = param.name, .name = param.name.text, .declared = param.type, .value = self.binding_count++, .spill = self.here() + 1 };
		self.program.ops.push({ .kind = BIND, .token = param.name, .operand = symbol.value, .depth = above, .count = cells, .symbol = param.type, .text = param.name.text });
		self.program.ops.push({ .kind = SPILL, .token = param.name, .operand = NO_ADDR, .count = symbol.value, .symbol = param.type });
		self.locals.set(param.name.text, symbol);
	}
	foreach (i, type : function.signature.ins) self.program.ops.push({ .kind = INTRINSIC, .token = function.token, .intrinsic = DROP });
}

<*
 The offset in the frame of the copy of a parameter, made the first time that its address is needed.
*>
fn long Parser.spill_slot(&self, Symbol* binding)
{
	Op* spill = &self.program.ops[binding.spill];
	if (spill.operand == NO_ADDR)
	{
		Symbol* type = binding.declared;
		self.frame = align_up(self.frame, math::min(type.align, MEMORY_ALIGNMENT));
		spill.operand = self.frame;
		self.current.locals.push({ binding.name, binding.token, self.frame, type.size, type });
		self.frame += type.size;
	}
	return spill.operand;
}

<*
 `addrof <name>` pushes the address of a parameter or of a typed `let`/`peek` binding, copied to the frame,
 and `addrof <name>.<member>` the one of a member, or through a `ptr S`.
*>
fn void Parser.addrof(&self, Token* keyword)
{
	Token* name = self.expect(keyword, WORD, "parameter name");
	if (self.member(name, name.text, true)) return;
	if (try function = self.generic_use(name) ?? self.method_use(name))
	{
		no_place_address(name, function);
		self.program.ops.push({ .kind = PUSH_FN, .token = name, .function = function, .type = function_type_of(&function.signature) });
		return;
	}
	Symbol*? binding = self.locals.get_ref(name.text);
	if (catch binding)
	{
		Symbol*? function = self.lookup(name.text);
		if (catch function) bad_addrof(name);
		if (function.kind != FUNCTION) bad_addrof(name);
		self.refer(name, function);
		self.deprecation(name, function);
		no_place_address(name, function.function);
		self.program.ops.push({ .kind = PUSH_FN, .token = name, .function = function.function, .type = function_type_of(&function.function.signature) });
		return;
	}
	if (binding.kind != BINDING) bad_addrof(name);
	self.refer(name, binding);
	if (binding.declared)
	{
		self.emit_memory(PUSH_LOCAL, name, self.spill_slot(binding), pointer_to(binding.declared.type));
		return;
	}
	self.program.ops[binding.spill].operand = LATE_ADDR;
	self.program.ops.push({ .kind = SPILL_ADDR, .token = name, .operand = binding.value });
}

fn void bad_addrof(Token* name) @noreturn
{
	report(name, ADDROF_TARGET, "`addrof` needs a parameter, a member, or a function, `%s` is none of those", name.text);
	help("`addrof` takes a parameter, a typed binding, a member such as `p.x`, or a function");
	abort_compilation();
}

fn void Parser.external(&self, Token* keyword)
{
	Pending pending = self.take_pending();
	self.reject_pragmas(&pending, keyword, true, false);
	Token* name = self.function_name(keyword);
	List{Param} params;
	DString header;
	header.tinit();
	header.appendf("extern %s", self.qualified(name.text));
	Function* function = mem::tnew(Function, { .token = name, .name = name.text, .external = true, .export_name = pending.export_name, .noreturn = pending.noreturn });
	function.signature = self.signature(END, &params, name, &header);
	self.program.functions.push(function);
	// The C name stays the same, `libc::puts` is `puts` for the linker.
	self.declare(self.qualified(name.text), { .kind = FUNCTION, .token = name, .function = function, .text = header.str_view(), .deprecated = pending.deprecated });
}

<*
 Where `addin` looks for `name`: the directory of a dependency of the project of the file that includes
 it, the directory of that file for a path starting with `.`, else the search paths of that project.
 `file` is the path to look for in them; `owner` is the dependency that the file found belongs to.
*>
fn String[] Parser.directories(&self, Token* name, String* file, Package** owner)
{
	Package* package = self.packages.get(name.loc.file) ?? self.options.package;
	*owner = package;
	*file = string::tformat("%s%s", name.str, FILE_EXT);
	if (name.str.starts_with(".")) return one_directory(name.loc.file.path_tdirname()!!);
	if (!package) return self.search_paths;
	String first = name.str;
	String rest;
	if (try slash = name.str.index_of_char('/'))
	{
		first = name.str[:slash];
		rest = name.str[slash + 1..];
	}
	foreach (dependency : package.dependencies)
	{
		if (dependency.name != first) continue;
		*owner = dependency.package;
		// `addin "shapes"` is the root file of the library.
		*file = rest.len ? string::tformat("%s%s", rest, FILE_EXT) : dependency.package.root.file_tbasename()!!;
		return one_directory(dependency.package.root.path_tdirname()!!);
	}
	return package.is_dependency ? package.search_paths : self.search_paths;
}

// In temporary memory: a literal would not outlive the call.
fn String[] one_directory(String directory)
{
	String[] directories = mem::talloc_array(String, 1);
	directories[0] = directory;
	return directories;
}

fn String? Parser.locate(&self, Token* name)
{
	String file;
	Package* owner;
	foreach (directory : self.directories(name, &file, &owner))
	{
		String candidate = (String)path::tnew(string::tformat("%s/%s", directory, file))!!;
		if (!file::is_file(candidate)) continue;
		if (owner && !self.packages.has_key(candidate)) self.packages.set(candidate, owner);
		return candidate;
	}
	return MISSING~;
}

fn void Parser.include(&self, Token* keyword)
{
	self.top_level(keyword);
	Token* name = self.expect(keyword, STR, "include path");
	if (name.depth >= self.expansion_limit) self.expansion_limit_reached(name, "include");
	if (completion_point && name == include_completion) self.complete_include(name);
	String? found = self.locate(name);
	if (catch found)
	{
		report(name, INCLUDE_NOT_FOUND, "file `%s%s` not found", name.str, FILE_EXT);
		String file;
		Package* owner;
		String[] directories = self.directories(name, &file, &owner);
		note({}, "searched in: %s", string::tjoin(directories, ", "));
		help("a path that starts with `.` is relative to the file that includes it, one that starts with the name of a dependency of the project is in its library, the others are searched in the directories given with `-I`, then in the standard library");
		abort_compilation();
	}
	String canonical = canonical_path(found);
	// Going to the definition of the path opens the file.
	if (recording) mark(name, mem::tnew(Token, { .loc = { canonical, 1, 1, 0 } }), code_block(string::tformat("addin \"%s\"", name.str), canonical), false, 0, -1);
	bool known = self.included.contains(canonical);
	if (known && !self.multiple.has_key(canonical)) return;
	if (!known) self.included.push(canonical);
	self.push_file(found, read_source(found), name);
}

fn void duplicate(Token* name, String what) @noreturn
{
	report(name, DUPLICATE_NAME, "%s `%s` is declared twice", what, name.text);
	help("give each %s its own name", what);
	abort_compilation();
}

fn void bad_binding(Token* at, String message) @noreturn
{
	report(at, BINDING_SYNTAX, "%s", message);
	help("write the bindings as `<type> <name>`, ended by `in`: `let int a any b in ... end`");
	abort_compilation();
}

struct Binding
{
	Token*  name;
	Symbol* type;
}

<*
 `let` and `peek` bind the top values of the stack to names. The last name takes the
 top of the stack; `let` removes the values afterwards, `peek` leaves them in place.
 A type must accept the values (a widening or a known value that fits, then they are cast to it), `any`
 keeps the type of the stack, a struct binds all of its members.
*>
fn void Parser.bindings(&self, Token* keyword)
{
	if (!self.current) self.function_only(keyword);
	List{Binding} names;
	long total;
	while (true)
	{
		Token*? popped = self.next();
		if (catch popped) bad_binding(keyword, string::tformat("expected `in` after the `%s` bindings", keyword.text));
		Token* type = popped;
		if (type.kind == KEYWORD && type.keyword == IN) break;
		if (!is_type_start(type)) bad_binding(type, string::tformat("expected the type of a binding but found %s", type.kind.label));
		Binding binding;
		if (type.text != "any") binding.type = self.type_expr(type);
		binding.name = self.expect(type, WORD, "binding name");
		foreach (c : binding.name.text) if (c == '.') bad_binding(binding.name, "binding names cannot contain `.`");
		self.check_new(binding.name, true, true);
		foreach (other : names) if (other.name.text == binding.name.text) duplicate(binding.name, "binding");
		total += binding.type ? binding.type.members.len() : 1;
		names.push(binding);
	}
	if (names.len() == 0) bad_binding(keyword, string::tformat("`%s` needs at least one binding", keyword.text));
	self.blocks.push(self.here());
	self.scopes.push(self.shadows.len());
	bool unions;
	foreach (binding : names) if (binding.type && binding.type.type.is_union()) unions = true;
	if (unions)
	{
		Symbol*[] bound = mem::talloc_array(Symbol*, names.len());
		foreach (i, binding : names) bound[i] = binding.type;
		self.program.ops.push({ .kind = PACK, .token = keyword, .operand = keyword.keyword == PEEK ? 1 : 0, .bound = bound });
	}
	long above = total;
	foreach (binding : names)
	{
		long cells = binding.type ? binding.type.members.len() : 1;
		above -= cells;
		Symbol symbol = { .kind = BINDING, .token = binding.name, .name = binding.name.text, .declared = binding.type, .value = self.binding_count++, .spill = self.here() + 1 };
		Shadow shadow = { .name = binding.name.text };
		if (try previous = self.locals.get_ref(binding.name.text))
		{
			shadow.previous = *previous;
			shadow.existed = true;
		}
		self.shadows.push(shadow);
		self.locals.set(binding.name.text, symbol);
		self.program.ops.push({
			.kind = BIND, .token = keyword, .operand = symbol.value, .depth = above, .count = cells,
			.symbol = binding.type, .text = binding.name.text,
		});
		self.program.ops.push({ .kind = SPILL, .token = binding.name, .operand = NO_ADDR, .count = symbol.value, .symbol = binding.type, .depth = 1 });
	}
	if (unions && keyword.keyword == PEEK) self.emit(RESTORE, keyword);
	if (keyword.keyword == LET) for (long i = 0; i < total; i++) self.program.ops.push({ .kind = INTRINSIC, .token = keyword, .intrinsic = DROP });
}
