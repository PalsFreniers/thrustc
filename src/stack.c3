module thrust;
import std::collections, std::math;

excuse BAD_TYPES;

struct Cell
{
	DataType type;
	long     value;
	bool     known;
	Token*   token;
	String   ir;
	Cell[]   parts; // Of a struct: its values in the order of the `members` of its symbol, none of them a struct.
}

alias Stack = List{Cell};

struct Signature
{
	List{DataType} ins;
	List{DataType} outs;
}

fn Cell struct_cell(DataType type, Cell[] parts, Token* token) => { type, 0, false, token, "", parts };

<*
 The values that a cell is made of for the machine: those of a struct, else itself.
*>
fn Cell[] Cell.leaves(&self)
{
	if (self.type.is_struct()) return self.parts;
	Cell[] one = mem::talloc_array(Cell, 1);
	one[0] = *self;
	return one;
}

fn Cell[] leaves_of(Cell[] cells)
{
	List{Cell} leaves;
	leaves.tinit();
	foreach (&cell : cells) leaves.push_all(cell.leaves());
	return leaves.array_view();
}

<*
 The types of the values that the machine passes for values of `types`: a struct is all of its members.
*>
fn DataType[] leaf_types(DataType[] types)
{
	List{DataType} leaves;
	leaves.tinit();
	foreach (type : types) foreach (member : cells_of(type)) leaves.push(member.type);
	return leaves.array_view();
}

<*
 The value of type `type` made of the leaves of a struct from `first` on.
*>
fn Cell value_at(Cell[] leaves, sz first, DataType type, Token* token)
{
	return type.is_struct() ? struct_cell(type, leaves[first:cells_of(type).len], token) : leaves[first];
}

<*
 The types that `flatout` pushes for a struct, and that a cast to it takes: one for each member, and one for each
 element of an array member.
*>
fn DataType[] DataType.pieces(self)
{
	List{DataType} types;
	types.tinit();
	foreach (field : self.info().symbol.fields)
	{
		if (!field.type.is_array())
		{
			types.push(field.type);
			continue;
		}
		for (long i = 0; i < field.type.info().count; i++) types.push(field.type.pointee());
	}
	return types.array_view();
}

fn double as_double(long bits) => bitcast((ulong)bits, double);
fn long as_bits(double value) => (long)bitcast(value, ulong);

fn long wrap(long value, int bits)
{
	if (bits >= 64) return value;
	int shift = 64 - bits;
	return (value << shift) >> shift;
}

fn ulong unsigned_mask(int bits) => bits >= 64 ? ~0ul : (1ul << bits) - 1;

<*
 Known values are kept in a `long`: sign extended for signed types, zero extended for unsigned ones.
*>
fn long normalize(DataType kind, long value, int word)
{
	DataType type = kind.base();
	if (type == BOOL) return (long)(value != 0);
	if (type.is_float()) return as_bits(type.width(word) == 32 ? (double)(float)as_double(value) : as_double(value));
	int width = type.width(word);
	if (type.is_int() && !type.is_signed()) return (long)((ulong)value & unsigned_mask(width));
	return wrap(value, width);
}

fn String literal(DataType kind, long value, int word)
{
	DataType type = kind.base();
	if (type == BOOL) return value ? "true" : "false";
	if (type.is_address()) return value == 0 ? "null" : string::tformat("inttoptr (i%d %d to ptr)", word, wrap(value, word));
	if (type == STRING) unreachable();
	if (type.is_float()) return string::tformat("0x%016x", (ulong)value);
	return string::tformat("%d", wrap(value, type.width(word)));
}

<*
 Compile time strings carry their text in `ir`, which is unused for them.
*>
fn Cell string_cell(String text, Token* token) => { STRING, 0, true, token, text, {} };

fn String Cell.text(&self) => self.ir;

fn Cell known_cell(DataType type, long value, Token* token, int word)
{
	long normal = normalize(type, value, word);
	return { type, normal, true, token, literal(type, normal, word), {} };
}

<*
 The type of an integer literal: `int` unless it only fits an `uint`.
*>
fn DataType literal_type(long value, Token* token, int word)
{
	if (word >= 64 || (value >= -(1L << (word - 1)) && value < (1L << (word - 1)))) return INT;
	if (value >= 0 && value <= (long)unsigned_mask(word)) return UINT;
	report(token, LITERAL_RANGE, "the literal `%s` is out of the range of `int` and `uint`", token.text);
	help("on this target `int` and `uint` have %d bits, a larger value needs a computation or a float", word);
	abort_compilation();
}

fn Cell literal_cell(long value, Token* token, int word) => known_cell(literal_type(value, token, word), value, token, word);

fn String describe(Cell[] cells)
{
	DString text;
	text.init(tmem);
	foreach_r (cell : cells)
	{
		if (text.len()) text.append("` and `");
		text.append(cell.type.label());
	}
	return text.str_view();
}

<*
 The article before a type name: `an int`, `a uint8` (said "you int").
*>
fn String article(String word)
{
	if (word.starts_with("`")) word = word[1..];
	return word.len && "aeio".contains_char(word[0]) ? "an" : "a";
}

fn String or_nothing(String types) => types.len ? types : "nothing";

fn String code_or_nothing(String types) => types.len ? string::tformat("`%s`", types) : "nothing";

fn String describe_stack(Stack* stack)
{
	DString text;
	text.init(tmem);
	foreach (cell : *stack)
	{
		if (text.len()) text.append_char(' ');
		text.append(cell.type.label());
	}
	return text.str_view();
}

fn String describe_types(List{DataType}* types)
{
	DString text;
	text.init(tmem);
	foreach (type : *types)
	{
		if (text.len()) text.append_char(' ');
		text.append(type.label());
	}
	return text.str_view();
}

<*
 A known value of an unsigned 64 bit type with the top bit set does not fit in a `long`.
*>
fn bool is_big(Cell cell, int word) => cell.type.is_int() && !cell.type.is_signed() && cell.type.width(word) == 64 && cell.value < 0;

fn bool fits(Cell cell, DataType to, int word)
{
	if (!cell.known || !to.is_int()) return false;
	int width = to.width(word);
	bool big = is_big(cell, word);
	if (to.is_signed())
	{
		if (big) return false;
		if (width >= 64) return true;
		return cell.value >= -(1L << (width - 1)) && cell.value < (1L << (width - 1));
	}
	if (big) return width == 64;
	return cell.value >= 0 && (width >= 64 || cell.value <= (long)unsigned_mask(width));
}

<*
 A known float fits a `float32` when it is finite and in its range, or when it is infinite or NaN.
*>
fn bool fits_float(Cell cell, DataType to)
{
	if (!cell.known || !cell.type.is_float() || !to.is_float()) return false;
	if (to.width(64) >= cell.type.width(64)) return true;
	double value = as_double(cell.value);
	bool special = value != value || value - value != 0;
	return special || (value >= -3.4028234663852886e38 && value <= 3.4028234663852886e38);
}

<*
 Implicit widening between integers never loses a value.
*>
fn bool widens(DataType from, DataType to, int word)
{
	if (!from.is_int() || !to.is_int()) return false;
	if (from.is_signed() && !to.is_signed()) return false;
	return to.width(word) > from.width(word);
}

<*
 The implicit conversions: a lossless integer widening, a known value that fits, and `ptr` with `ptr T`.
*>
fn bool convertible(Cell cell, DataType from_to, int word)
{
	DataType from = cell.type;
	if (from == from_to) return true;
	if (from.is_float() && from_to.is_float()) return from.width(word) < from_to.width(word) || fits_float(cell, from_to);
	if (from.is_pointer() && from_to.is_pointer()) return from == PTR || from_to == PTR;
	if (from.is_int() && from_to.is_int()) return widens(from, from_to, word) || fits(cell, from_to, word);
	return false;
}

fn bool numeric(DataType type) => type.base().is_int() || type.base().is_float();

fn double float_value(Cell cell, int word)
{
	DataType type = cell.type.base();
	if (type.is_float()) return as_double(cell.value);
	if (type.is_signed()) return (double)cell.value;
	return (double)((ulong)cell.value & unsigned_mask(type.width(word)));
}

fn double power_of_two(int exponent) => exponent >= 64 ? 18446744073709551616.0 : (double)(1UL << exponent);

<*
 Converting a float to an integer saturates, and NaN gives 0.
*>
fn long saturate(double value, DataType to, int word)
{
	if (value != value) return 0;
	int width = to.width(word);
	if (to.is_signed())
	{
		double limit = power_of_two(width - 1);
		if (value >= limit) return width == 64 ? (long)0x7FFFFFFFFFFFFFFF : (1L << (width - 1)) - 1;
		if (value <= -limit) return width == 64 ? (long)0x8000000000000000 : -(1L << (width - 1));
		return (long)value;
	}
	if (value <= 0) return 0;
	if (value >= power_of_two(width)) return (long)unsigned_mask(width);
	return (long)(ulong)value;
}

fn Cell known_convert(Cell cell, DataType type, int word)
{
	DataType to = type.base();
	if (to.is_float()) return known_cell(type, as_bits(float_value(cell, word)), cell.token, word);
	if (cell.type.base().is_float()) return known_cell(type, saturate(as_double(cell.value), to, word), cell.token, word);
	return known_cell(type, cell.value, cell.token, word);
}

// The number of deferred codes being lowered around the current op.
sz deferring;

<*
 A word found fewer values on the stack than it takes.
*>
fn void missing_values(Token* token, String fmt, args...) @noreturn
{
	report(token, NOT_ENOUGH_VALUES, fmt, ...args);
	if (deferring) note(token.loc, "deferred code starts from an empty stack: the values of its block are not its own");
	help("a word takes its arguments from the top of the stack, push them before it");
	abort_compilation();
}

fn String cast_syntax(DataType type) => string::tformat("@%s", spelled(type));

fn void bad_cast(Token* token, String message, String advice) @noreturn
{
	report(token, INVALID_CAST, "%s", message);
	help("%s", advice);
	abort_compilation();
}

fn Cell cast_cell(Lowerer* out, Cell cell, DataType type, int word)
{
	if (cell.type == type) return cell;
	if (cell.type == STRING || type == STRING) bad_cast(cell.token, "a string cannot be cast", "a string is several values, cast them one by one");
	if (type.is_struct() || cell.type.is_struct()) bad_cast(cell.token, string::tformat("cannot cast %s `%s` to %s `%s`", article(cell.type.label()), cell.type.label(), article(type.label()), type.label()), "`flatout` replaces a struct by its members, and a cast to a struct takes its members");
	if ((cell.type.base().is_float() || type.base().is_float()) && (!numeric(cell.type) || !numeric(type))) bad_cast(cell.token, string::tformat("cannot cast a `%s` to a `%s`", cell.type.label(), type.label()), "a float only converts to and from integers and floats");
	if (cell.known) return known_convert(cell, type, word);
	if (!out) return { type, 0, false, cell.token, "", {} };
	return { type, 0, false, cell.token, out.cast(cell, type), {} };
}

<*
 The type of the result of an operator whose operands are `a` (top of the stack) and `b`.
*>
fn DataType? result_type(Intrinsic op, DataType a, DataType b, int word = 64)
{
	if (a.is_nominal() || b.is_nominal()) return nominal_result(op, a, b, word);
	if (a.is_float() || b.is_float()) return float_result(op, a, b);
	if (a.is_function() || b.is_function()) return a == b && compares(op) ? BOOL : BAD_TYPES~;
	bool ints = a.is_int() && b.is_int();
	DataType common = a == b ? a : (widens(a, b, word) ? b : (widens(b, a, word) ? a : NO_TYPE));
	switch (op)
	{
		case PLUS:
			if (ints && common != NO_TYPE) return common;
			if (a.is_int() && b.is_pointer()) return b;
			if (a.is_pointer() && b.is_int()) return a;
		case MINUS:
			if (ints && common != NO_TYPE) return common;
			if (a.is_int() && b.is_pointer()) return b;
			if (a.is_pointer() && b.is_pointer() && (a == b || a == PTR || b == PTR)) return INT;
		case MUL: case DIV: case MOD: case MAX: case MIN:
			if (ints && common != NO_TYPE) return common;
		case SHR: case SHL:
			if (ints) return b;
		case EQ: case NE: case GT: case LT: case GE: case LE:
			if (ints && common != NO_TYPE) return BOOL;
			if (a.is_pointer() && b.is_pointer() && (a == b || a == PTR || b == PTR)) return BOOL;
			if ((op == EQ || op == NE) && a == STRING && b == STRING) return BOOL;
		case AND: case OR: case XOR:
			if (ints && common != NO_TYPE) return common;
			if (a == BOOL && b == BOOL) return BOOL;
		case NOT:
			if (a.is_int()) return a;
		case INV:
			if (a == BOOL) return BOOL;
		default:
			unreachable();
	}
	return BAD_TYPES~;
}

fn DataType float_operands(DataType a, DataType b)
{
	if (!a.is_float()) return b;
	if (!b.is_float()) return a;
	return a == FLOAT64 || b == FLOAT64 ? FLOAT64 : FLOAT32;
}

<*
 Floats combine with floats, the wider one wins, and with integers, which become the float.
 There is no remainder, no bit operation and no shift on floats.
*>
fn DataType? float_result(Intrinsic op, DataType a, DataType b)
{
	if (!(a.is_float() || a.is_int()) || !(b.is_float() || b.is_int())) return BAD_TYPES~;
	switch (op)
	{
		case PLUS: case MINUS: case MUL: case DIV: case MAX: case MIN: return float_operands(a, b);
		case EQ: case NE: case GT: case LT: case GE: case LE:          return BOOL;
		default:                                                       return BAD_TYPES~;
	}
}

<*
 Enums compare. Flags also combine with the bit operations, and `+` adds a flag, `-` removes one.
*>
fn DataType? enum_result(Intrinsic op, DataType type)
{
	if (compares(op)) return BOOL;
	if (type.is_flags() && (op == PLUS || op == MINUS || op == AND || op == OR || op == XOR || op == NOT)) return type;
	return BAD_TYPES~;
}

<*
 A nominal type only combines with itself, with the operators of the type it is made of. A pointer
 can only be compared, and a shift count is an ordinary integer.
*>
fn DataType? nominal_result(Intrinsic op, DataType a, DataType b, int word)
{
	if ((op == SHL || op == SHR) && b.is_nominal() && !b.is_enum() && b.base().is_int() && a.is_int()) return b;
	if (op == NOT || op == INV) b = a;
	if (a != b) return BAD_TYPES~;
	if (a.is_enum()) return enum_result(op, a);
	DataType base = a.base();
	DataType? result = result_type(op, base, base, word);
	if (catch result) return BAD_TYPES~;
	if (compares(op)) return BOOL;
	if (base.is_address()) return BAD_TYPES~;
	return a;
}

fn bool foldable(Intrinsic op, long divisor, DataType type, int word) => (op != DIV && op != MOD) || ((ulong)divisor & unsigned_mask(type.width(word))) != 0;

<*
 Folds an operation on known values. `a` is the top of the stack, `b` the value below it,
 and both are of `type`. Shifts take the type of `b` and any integer as the count.
*>
fn long fold_value(Intrinsic op, long a, long b, DataType type, int word, Token* token)
{
	if (!foldable(op, a, type, word))
	{
		report(token, DIVISION_BY_ZERO, "division by zero in a compile time expression");
		help("the divisor is known to be 0 while compiling, check the value of the constants it uses");
		abort_compilation();
	}
	int width = type.width(word);
	bool is_signed = type.base().is_signed();
	ulong mask = unsigned_mask(width);
	ulong ua = (ulong)a & mask;
	ulong ub = (ulong)b & mask;
	switch (op)
	{
		case PLUS:  return normalize(type, b + a, word);
		case MINUS: return normalize(type, b - a, word);
		case MUL:   return normalize(type, b * a, word);
		case DIV:   return normalize(type, is_signed ? (a == -1 ? -b : b / a) : (long)(ub / ua), word);
		case MOD:   return normalize(type, is_signed ? (a == -1 ? 0 : b % a) : (long)(ub % ua), word);
		case SHR:   return normalize(type, is_signed ? b >> (a & (long)(width - 1)) : (long)(ub >> (a & (long)(width - 1))), word);
		case SHL:   return normalize(type, b << (a & (long)(width - 1)), word);
		case AND:   return b & a;
		case OR:    return b | a;
		case XOR:   return b ^ a;
		case NOT:   return normalize(type, ~a, word);
		case INV:   return (long)(a == 0);
		case EQ:    return (long)(b == a);
		case NE:    return (long)(b != a);
		case GT:    return (long)(is_signed ? b > a : ub > ua);
		case LT:    return (long)(is_signed ? b < a : ub < ua);
		case GE:    return (long)(is_signed ? b >= a : ub >= ua);
		case LE:    return (long)(is_signed ? b <= a : ub <= ua);
		case MAX:   return is_signed ? math::max(a, b) : (long)math::max(ua, ub);
		case MIN:   return is_signed ? math::min(a, b) : (long)math::min(ua, ub);
		default:    unreachable();
	}
}

<*
 Gives both operands of a binary operator the same type: a known value takes the type of the other
 operand when it fits in it, otherwise the narrower one is widened.
*>
fn void unify(Cell* a, Cell* b, int word)
{
	if (a.type.is_float() && b.type.is_float() && a.type != b.type)
	{
		if (fits_float(*a, b.type))
		{
			*a = known_cell(b.type, a.value, a.token, word);
		}
		else if (fits_float(*b, a.type))
		{
			*b = known_cell(a.type, b.value, b.token, word);
		}
		return;
	}
	if (a.type == b.type || !a.type.is_int() || !b.type.is_int()) return;
	if (fits(*a, b.type, word))
	{
		a.type = b.type;
		a.ir = literal(a.type, a.value, word);
	}
	else if (fits(*b, a.type, word))
	{
		b.type = a.type;
		b.ir = literal(b.type, b.value, word);
	}
}

fn long pointee_size(DataType pointer, int word) => pointer.is_typed_pointer() ? pointer.pointee().bytes(word / 8) : 1;

<*
 Applies the stack effect of an intrinsic. Without a lowerer only compile time
 evaluation is possible; with one, values that are not known become IR.
*>
fn void apply(Stack* stack, Intrinsic op, Token* token, int bits, Lowerer* out = null, DataType target = NO_TYPE)
{
	if (stack.len() < op.pops) missing_values(token, "not enough arguments for the `%s` intrinsic: it takes %s but the stack has %d", op.word, plural(op.pops, "value"), stack.len());
	Cell[7] c;
	for (int i = 0; i < op.pops; i++) c[i] = stack.pop()!!;
	switch (op)
	{
		case DUP:       stack.push_all({ c[0], c[0] });
		case SWAP:      stack.push_all({ c[0], c[1] });
		case SWAP2:     stack.push_all({ c[1], c[0], c[3], c[2] });
		case OVER:      stack.push_all({ c[1], c[0], c[1] });
		case ROT:       stack.push_all({ c[1], c[0], c[2] });
		case DROP:      break;
		case CAST:      stack.push(cast_cell(out, c[0], target, bits));
		case PLUS: case MINUS: case MUL: case DIV: case MOD: case SHR: case SHL: case AND: case OR: case XOR:
		case NOT: case INV: case EQ: case NE: case GT: case LT: case GE: case LE: case MAX: case MIN:
			if (op.pops == 2 && op != SHL && op != SHR) unify(&c[0], &c[1], bits);
			DataType? type = result_type(op, c[0].type, c[1].type, bits);
			if (catch type) fail(token, OPERAND_TYPES, "invalid argument types for the `%s` intrinsic: got `%s`", op.word, describe(c[:op.pops]));
			stack.push(operate(out, op, c[:op.pops], type, bits, token));
		default:
			if (!out) not_compile_time(token, string::tformat("the `%s` intrinsic cannot be used in a compile time expression", op.word));
			out.effect(op, c[:op.pops], stack, token);
	}
}

fn DataType common_type(DataType a, DataType b, int word)
{
	if (a.is_float() || b.is_float()) return float_operands(a, b);
	return a == b ? a : (widens(a, b, word) ? b : a);
}

fn long fold_float(Intrinsic op, double a, double b, DataType type, int word, Token* token)
{
	bool single = type.width(word) == 32;
	if (single)
	{
		a = (double)(float)a;
		b = (double)(float)b;
	}
	double result;
	switch (op)
	{
		case PLUS:  result = b + a;
		case MINUS: result = b - a;
		case MUL:   result = b * a;
		case DIV:   result = b / a;
		case MAX:   result = b != b ? a : (a != a ? b : (b > a ? b : a));
		case MIN:   result = b != b ? a : (a != a ? b : (b < a ? b : a));
		case EQ:    return (long)(b == a);
		case NE:    return (long)(b != a);
		case GT:    return (long)(b > a);
		case LT:    return (long)(b < a);
		case GE:    return (long)(b >= a);
		case LE:    return (long)(b <= a);
		default:    unreachable();
	}
	return as_bits(single ? (double)(float)result : result);
}

fn bool compares(Intrinsic op) => op == EQ || op == NE || op == GT || op == LT || op == GE || op == LE;

<*
 `type` is the type of the result, `c[0]` the top of the stack.
*>
fn Cell operate(Lowerer* out, Intrinsic op, Cell[] c, DataType type, int word, Token* token)
{
	if (c[0].type == STRING)
	{
		bool same = c[0].text() == c[1].text();
		return known_cell(BOOL, (long)(op == EQ ? same : !same), token, word);
	}
	bool known = c[0].known && (c.len < 2 || c[1].known);
	if (type.is_flags() && op == PLUS) op = OR;
	if (type.is_flags() && op == MINUS)
	{
		if (known) return known_cell(type, c[1].value & ~c[0].value, token, word);
		return { type, 0, false, token, out ? out.flag_minus(c, type) : "", {} };
	}
	if ((op == PLUS || op == MINUS) && (c[0].type.is_pointer() || c[1].type.is_pointer()))
	{
		bool both = c[0].type.is_pointer() && c[1].type.is_pointer();
		Cell pointer = both || c[1].type.is_pointer() ? c[1] : c[0];
		DataType shape = both ? (c[0].type == PTR ? c[1].type : c[0].type) : pointer.type;
		if (known)
		{
			long size = pointee_size(shape, word);
			if (both) return known_cell(type, (c[1].value - c[0].value) / size, token, word);
			Cell index = c[0].type.is_pointer() ? c[1] : c[0];
			return known_cell(type, op == PLUS ? pointer.value + index.value * size : pointer.value - index.value * size, token, word);
		}
		if (!out) return { type, 0, false, token, "", {} };
		return { type, 0, false, token, out.pointer_op(op, c, type, shape), {} };
	}
	DataType operands = type;
	if (op == SHL || op == SHR)
	{
		operands = c[1].type;
	}
	else if (op == NOT || op == INV || c[0].type.is_pointer())
	{
		operands = c[0].type;
	}
	else if (compares(op))
	{
		operands = common_type(c[0].type, c[1].type, word);
	}
	if (operands.base().is_float())
	{
		if (!known)
		{
			String ir = out ? out.float_op(op, c, operands) : "";
			return { type, 0, false, token, ir, {} };
		}
		double other = c.len > 1 ? float_value(c[1], word) : 0.0;
		return known_cell(type, fold_float(op, float_value(c[0], word), other, operands, word, token), token, word);
	}
	if (!out && !known) return { type, 0, false, token, "", {} };
	if (known && (!out || foldable(op, c[0].value, operands, word)))
	{
		return known_cell(type, fold_value(op, c[0].value, c.len > 1 ? c[1].value : 0, operands, word, token), token, word);
	}
	return { type, 0, false, token, out.value_op(op, c, type, operands), {} };
}
