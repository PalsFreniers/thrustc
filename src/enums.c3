module thrust;
import std::collections;

excuse NO_ENUM_VALUE;

struct EnumState
{
	List{ulong} used;
	bool        has_previous;
	ulong       previous;
}

fn bool EnumState.taken(&self, ulong value)
{
	foreach (other : self.used) if (other == value) return true;
	return false;
}

fn int bit_length(ulong value)
{
	int length;
	while (value != 0)
	{
		length++;
		value >>= 1;
	}
	return length;
}

<*
 The value of an enumerator that has none: the one after the previous, going around the type, or for
 flags the next power of two, that is not taken yet.
*>
fn ulong? EnumState.automatic(&self, int width, bool flags)
{
	ulong mask = unsigned_mask(width);
	if (!flags)
	{
		ulong start = self.has_previous ? (self.previous + 1) & mask : 0;
		ulong value = start;
		while (self.taken(value))
		{
			value = (value + 1) & mask;
			if (value == start) return NO_ENUM_VALUE~;
		}
		return value;
	}
	int first = self.has_previous ? bit_length(self.previous) : 0;
	if (first >= width) first = 0;
	int exponent = first;
	while (self.taken(1UL << exponent))
	{
		exponent = (exponent + 1) % width;
		if (exponent == first) return NO_ENUM_VALUE~;
	}
	return 1UL << exponent;
}

<*
 `enum [flag] <integer type> <name> <enumerator> [const <expr> end] ... end`. The enum is a nominal
 integer type, its enumerators are the constants `<name>::<enumerator>`.
*>
fn void bad_enum_type(Token* token, String message) @noreturn
{
	report(token, ENUM_TYPE, "%s", message);
	help("an enum is written `enum <integer type> <name> ... end`, such as `enum uint8 Color RED GREEN end`");
	abort_compilation();
}

fn void Parser.enumeration(&self, Token* keyword)
{
	self.top_level(keyword);
	Token*? first = self.next();
	if (catch first) bad_enum_type(keyword, "expected the type of the enum");
	bool flags = first.kind == WORD && first.text == "flag";
	Token* type_token = flags ? self.expect_type(first) : first;
	DataType base = UINT;
	if (type_token.text != "any")
	{
		if (!is_type_start(type_token)) bad_enum_type(type_token, string::tformat("expected the integer type of the enum but found %s", type_token.kind.label));
		Symbol* underlying = self.type_expr(type_token);
		if (underlying.is_struct || !underlying.type.is_int()) bad_enum_type(type_token, string::tformat("the type of an enum must be an integer type, not `%s`", underlying.name));
		base = underlying.type;
	}
	int width = base.width(self.bits);
	if (flags && base.is_signed())
	{
		base = int_type(width, false, self.bits);
		warn(type_token, SIGNED_FLAGS, "the flags of an enum are unsigned, `%s` is used as `%s`", type_token.text, base.label());
	}
	Token* name = self.expect(type_token, WORD, "enum name");
	self.check_new(name);
	String full = self.qualified(name.text);
	self.read_claims(full);
	DataType type = enum_of(base, full, flags);
	Symbol symbol = { .kind = TYPE, .token = name, .name = full, .type = type, .size = base.bytes(self.bytes), .align = base.bytes(self.bytes) };
	symbol.members.push({ "", type, 0 });
	EnumState state;
	while (true)
	{
		Token*? popped = self.next();
		if (catch popped) unclosed_definition(name, "expected `end` at the end of the enum definition");
		Token* member = popped;
		if (member.kind == KEYWORD && member.keyword == END) break;
		if (member.kind != WORD)
		{
			report(member, ENUMERATOR_NAME, "expected an enumerator name but found %s", member.kind.label);
			help("an enumerator is a name, with an optional value: `RED GREEN BLUE const 10 end`");
			abort_compilation();
		}
		foreach (existing : symbol.fields) if (existing.name == member.text)
		{
			report(member, DUPLICATE_ENUMERATOR, "enumerator `%s` already exists in the enum", member.text);
			help("give each enumerator its own name, two names can have the same value with `const`");
			abort_compilation();
		}
		Token*? following = self.next();
		if (catch following) unclosed_definition(member, "expected `end` at the end of the enum definition");
		ulong raw;
		if (following.kind == KEYWORD && following.keyword == CONST)
		{
			raw = self.explicit_enumerator(member, base, flags);
		}
		else
		{
			self.unread(following);
			ulong? value = state.automatic(width, flags);
			if (catch value)
			{
				report(member, ENUM_FULL, "no value is left for the enumerator `%s`", member.text);
				help("every %s of `%s` is taken, use a wider integer type", flags ? "bit" : "value", base.label());
				abort_compilation();
			}
			raw = value;
		}
		if (!state.taken(raw)) state.used.push(raw);
		state.previous = raw;
		state.has_previous = true;
		symbol.fields.push({ member.text, type, normalize(base, (long)raw, self.bits), member });
	}
	if (symbol.fields.len() == 0)
	{
		report(name, EMPTY_ENUM, "an enum needs at least one enumerator");
		help("list its enumerators before `end`: `enum uint8 %s FIRST SECOND end`", name.text);
		abort_compilation();
	}
	self.declare(full, symbol);
}

<*
 `<enumerator> const <expr> end`: a known integer that fits the type, and a power of two for flags.
*>
fn ulong Parser.explicit_enumerator(&self, Token* member, DataType base, bool flags)
{
	Cell value = self.eval(member);
	if (!value.type.is_int()) fail(member, ENUMERATOR_VALUE, "the value of an enumerator must be an integer but it is of type `%s`", value.type.label());
	if (!fits(value, base, self.bits))
	{
		report(member, ENUMERATOR_VALUE, "the value of `%s` is out of the range of `%s`", member.text, base.label());
		help("use a value that fits, or a wider integer type for the enum");
		abort_compilation();
	}
	ulong raw = (ulong)value.value & unsigned_mask(base.width(self.bits));
	if (flags && (raw == 0 || (raw & (raw - 1)) != 0))
	{
		report(member, FLAG_VALUE, "the value of the flag `%s` must be a power of two", member.text);
		help("a flag is one bit, combine flags in a `const` outside of the enum");
		abort_compilation();
	}
	return raw;
}

<*
 `Name::ENUMERATOR`: the enum that the name is of, if it is one, and the enumerator when there is one.
*>
fn Field* Parser.find_enumerator(&self, String text, Symbol** owner)
{
	*owner = null;
	// The last `::`: the enum itself can be in a namespace, `io::Mode::READ`.
	sz? separator = text.rindex_of("::");
	if (catch separator) return null;
	Symbol*? type = self.lookup_type(text[:separator]);
	if (catch type) return null;
	if (type.kind != TYPE || !type.type.is_enum()) return null;
	*owner = type;
	foreach (&field : type.fields) if (field.name == text[separator + 2..]) return field;
	return null;
}

fn Cell? Parser.enumerator_cell(&self, Token* token)
{
	Symbol* owner;
	Field* field = self.find_enumerator(token.text, &owner);
	if (!owner) return NO_ENUM_VALUE~;
	sz separator = token.text.rindex_of("::")!!;
	self.refer(token, owner, 0, separator);
	if (field) self.refer_field(token, owner, field, separator + 2, field.name.len);
	if (!field)
	{
		String wanted = token.text[separator + 2..];
		report(token, UNKNOWN_ENUMERATOR, "the enum `%s` has no enumerator `%s`", owner.name, wanted);
		List{String} names;
		names.tinit();
		foreach (enumerator : owner.fields) names.push(enumerator.name);
		suggest(wanted, names.array_view());
		abort_compilation();
	}
	return known_cell(owner.type, field.offset, token, self.bits);
}

fn bool Parser.has_enumerator(&self, String text)
{
	Symbol* owner;
	return self.find_enumerator(text, &owner) != null;
}
