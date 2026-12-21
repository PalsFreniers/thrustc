module thrust;
import std::collections;

<*
 A user defined operator is an ordinary function that is picked by the types on the stack.
 `params` are the types of the operands, the first one being the deepest.
*>
struct Operator
{
	Intrinsic     op;
	bool          strict;
	Function*     function;
	List{Symbol*} params;
	long          cells;
}

fn bool overloadable(Intrinsic op)
{
	switch (op)
	{
		case PLUS: case MINUS: case MUL: case DIV: case MOD: case SHR: case SHL: case AND: case OR: case XOR:
		case NOT: case INV: case EQ: case NE: case GT: case LT: case GE: case LE: case MAX: case MIN:
		case LOAD_T: case STORE_T:
			return true;
		default:
			return false;
	}
}

fn String Intrinsic.mangled(self)
{
	switch (self)
	{
		case PLUS:    return "add";
		case MINUS:   return "sub";
		case MUL:     return "mul";
		case DIV:     return "div";
		case MOD:     return "mod";
		case SHR:     return "shr";
		case SHL:     return "shl";
		case AND:     return "and";
		case OR:      return "or";
		case XOR:     return "xor";
		case NOT:     return "not";
		case INV:     return "inv";
		case EQ:      return "eq";
		case NE:      return "ne";
		case GT:      return "gt";
		case LT:      return "lt";
		case GE:      return "ge";
		case LE:      return "le";
		case MAX:     return "max";
		case MIN:     return "min";
		case LOAD_T:  return "load";
		default:      return "store";
	}
}

fn bool same_operand(Symbol* a, Symbol* b) => a.type == b.type;

fn bool Operator.same_params(&self, Symbol*[] other, bool reversed)
{
	if (other.len != self.params.len()) return false;
	foreach (i, param : self.params) if (!same_operand(param, other[reversed ? other.len - 1 - i : i])) return false;
	return true;
}

<*
 Two operators conflict when the same stack can select both of them.
*>
fn bool Operator.conflicts(&self, Operator* other)
{
	Symbol*[] params = other.params.array_view();
	if (self.same_params(params, false)) return true;
	return (!self.strict || !other.strict) && self.same_params(params, true);
}

<*
 Whether the cells at `start` of the stack are the operands, in the order given by `reversed`. Operands that
 are structs must come from a struct of the same type, other operands only need the same type.
*>
fn bool Operator.matches(&self, Stack* stack, bool reversed)
{
	if (stack.len() < self.cells) return false;
	long position = stack.len() - self.cells;
	for (sz i = 0; i < self.params.len(); i++)
	{
		Symbol* param = self.params[reversed ? self.params.len() - 1 - i : i];
		foreach (member : param.members)
		{
			Cell cell = (*stack)[position++];
			if (cell.type != member.type || (param.is_struct && cell.group != group_of(param))) return false;
		}
	}
	return true;
}

struct OperatorMatch
{
	Operator* operator;
	bool      reversed;
}

fn OperatorMatch Program.find_operator(&self, Intrinsic op, Stack* stack)
{
	foreach (&candidate : self.operators)
	{
		if (candidate.op != op) continue;
		if (candidate.matches(stack, false)) return { candidate, false };
		if (!candidate.strict && candidate.params.len() == 2 && candidate.matches(stack, true)) return { candidate, true };
	}
	return { null, false };
}

<*
 The operator `,` or `.` that reads or writes through exactly this pointer type.
*>
fn Operator* Program.accessor(&self, Intrinsic op, DataType pointer)
{
	foreach (&candidate : self.operators)
	{
		if (candidate.op == op && candidate.params[candidate.params.len() - 1].type == pointer) return candidate;
	}
	return null;
}

<*
 The operators of the user are functions, a compile time expression cannot call them.
*>
fn void check_compile_time(Program* program, Stack* stack, Intrinsic op, Token* token)
{
	if (program.operators.len() > 0 && overloadable(op) && program.find_operator(op, stack).operator)
	{
		report(token, OPERATOR_COMPILE_TIME, "the operator `%s` is user defined and cannot be used in a compile time expression", op.word);
		help("an operator of the program is a function, it only runs with the program: compute the value in a function");
		abort_compilation();
	}
}

fn void Parser.reject_operator(&self, Stack* stack, Intrinsic op, Token* token) => check_compile_time(&self.program, stack, op, token);

fn void Lowerer.reject_operator(&self, Stack* stack, Intrinsic op, Token* token) => check_compile_time(self.unit.program, stack, op, token);

fn void bad_operator_symbol(Token* token, String message) @noreturn
{
	report(token, OPERATOR_SYMBOL, "%s", message);
	help("the operators that a program defines are `+ - * / %% << >> & | ^ = != < > <= >= [+] [-] ~ !`, `,` and `.`");
	abort_compilation();
}

fn void bad_accessor(Token* token, String message) @noreturn
{
	report(token, ACCESSOR_FORM, "%s", message);
	help("write them as `operator , ptr T name -> T as ... end` and `operator strict . T value ptr T target as ... end`");
	abort_compilation();
}

fn void bad_result(Token* token, String message) @noreturn
{
	report(token, OPERATOR_RESULT, "%s", message);
	help("give the result after `->`, for example `-> bool as` for a comparison");
	abort_compilation();
}

fn String operator_name(Intrinsic op, List{Symbol*}* params)
{
	DString name;
	name.init(tmem);
	name.appendf("operator.%s", op.mangled());
	foreach (param : *params)
	{
		name.append_char('.');
		foreach (c : param.name) name.append_char(c.is_alnum() ? c : '_');
	}
	return name.str_view();
}

<*
 `operator [strict] <symbol> <parameters> [-> <type>] as ... end`
*>
fn void Parser.operator(&self, Token* keyword)
{
	Pending pending = self.take_pending();
	self.reject_pragmas(&pending, keyword, true, true);
	self.top_level(keyword);
	Token*? first = self.next();
	if (catch first) bad_operator_symbol(keyword, "expected an operator after `operator`");
	bool strict = first.kind == KEYWORD && first.keyword == STRICT;
	Token* symbol = strict ? self.expect(first, WORD, "operator symbol") : first;
	Intrinsic? found = symbol.kind == WORD ? find_intrinsic(symbol.text) : MISSING~;
	if (catch found) bad_operator_symbol(symbol, "expected an operator after `operator`");
	Intrinsic op = found;
	if (!overloadable(op)) bad_operator_symbol(symbol, string::tformat("the `%s` intrinsic cannot be overloaded", symbol.text));
	if (strict && op.pops == 1)
	{
		report(symbol, STRICT_UNARY, "`strict` has no meaning for the unary operator `%s`", symbol.text);
		help("`strict` fixes the order of two operands, remove it");
		abort_compilation();
	}
	Function* function = self.open_function(keyword, symbol, &pending);
	List{Param} params;
	function.signature = self.signature(AS, &params, symbol);
	Operator operator = { .op = op, .strict = strict || op == STORE_T, .function = function };
	foreach (param : params)
	{
		operator.params.push(param.type);
		operator.cells += param.type.members.len();
	}
	function.name = operator_name(op, &operator.params);
	function.internal = function.export_name.len == 0;
	self.check_operator(symbol, &operator, strict);
	self.program.operators.push(operator);
	self.program.functions.push(function);
	self.bind_parameters(function, &params);
}

fn void Parser.check_operator(&self, Token* symbol, Operator* operator, bool strict)
{
	Intrinsic op = operator.op;
	Signature* signature = &operator.function.signature;
	if (operator.params.len() != op.pops)
	{
		report(symbol, OPERATOR_OPERANDS, "the operator `%s` takes %s", symbol.text, plural(op.pops, "operand"));
		help("declare one typed parameter per operand: `operator %s %s`", symbol.text, op.pops == 1 ? "Vec a -> Vec as" : "Vec a Vec b -> Vec as");
		abort_compilation();
	}
	if (op == LOAD_T)
	{
		DataType pointer = operator.params[0].type;
		if (!pointer.is_typed_pointer() || signature.outs.len() != cells_of(pointer.pointee()).len || !self.yields(signature, pointer.pointee())) bad_accessor(symbol, "the operator `,` must take a `ptr T` and return a `T`");
	}
	else if (op == STORE_T)
	{
		DataType pointer = operator.params[1].type;
		if (!strict) bad_accessor(symbol, "the operator `.` must be `strict`");
		if (!pointer.is_typed_pointer() || pointer.pointee() != operator.params[0].type || signature.outs.len() != 0) bad_accessor(symbol, "the operator `.` must take a `T` and a `ptr T`, and return nothing");
	}
	else if (compares(op))
	{
		if (signature.outs.len() != 1 || signature.outs[0] != BOOL) bad_result(symbol, string::tformat("the comparison `%s` must return a `bool`", symbol.text));
	}
	else if (signature.outs.len() == 0)
	{
		bad_result(symbol, string::tformat("the operator `%s` must return a value", symbol.text));
	}
	if (op != LOAD_T && op != STORE_T) self.check_not_builtin(symbol, operator);
	foreach (&other : self.program.operators) if (other.op == op && other.conflicts(operator))
	{
		report(symbol, OPERATOR_DEFINED, "the operator `%s` is already defined for these types", symbol.text);
		note(other.function.token.loc, "first defined here");
		help("without `strict`, an operator also takes its operands in the other order");
		abort_compilation();
	}
}

fn bool Parser.yields(&self, Signature* signature, DataType type)
{
	foreach (i, member : cells_of(type)) if (signature.outs[i] != member.type) return false;
	return true;
}

<*
 The operators that the compiler has for the types, those of the plain values, cannot be redefined.
*>
fn void Parser.check_not_builtin(&self, Token* symbol, Operator* operator)
{
	foreach (param : operator.params) if (param.is_struct || param.members.len() != 1) return;
	DataType top = operator.params[operator.params.len() - 1].type;
	DataType below = operator.params[0].type;
	if (@ok(result_type(operator.op, top, below, self.bits)) || (!operator.strict && @ok(result_type(operator.op, below, top, self.bits))))
	{
		report(symbol, OPERATOR_DEFINED, "the operator `%s` already exists for these types", symbol.text);
		help("the compiler already defines it for these types: a program defines operators for structs, unions and mixes such as `Cents int`");
		abort_compilation();
	}
}

<*
 `,T` and `.T` read and write a `T` at the address on the stack, `,T.member` and `.T.member` only that
 member: they are the `,` and `.` operators of `ptr T`, or of `ptr` the type of the member.
 Words that the user defined come first, this is for the unknown ones.
*>
fn bool Parser.accessor_sugar(&self, Token* token)
{
	String text = token.text;
	if (text.len < 2 || (text[0] != ',' && text[0] != '.')) return false;
	bool read = text[0] == ',';
	String rest = text[1..];
	sz dot = -1;
	foreach (i, c : rest) if (c == '.')
	{
		dot = i;
		break;
	}
	String name = dot < 0 ? rest : rest[:dot];
	Symbol*? type = self.generic_type(token, 1, name) ?? self.lookup_type(name);
	if (catch type) return false;
	if (type.kind != TYPE) return false;
	Intrinsic access = read ? LOAD_T : STORE_T;
	self.program.ops.push({ .kind = EXPECT, .token = token, .type = pointer_to(type.type) });
	if (dot < 0)
	{
		self.program.ops.push({ .kind = INTRINSIC, .token = token, .intrinsic = access });
		return true;
	}
	if (!type.type.has_fields()) no_members(token, string::tformat("type `%s` has no members", name));
	Access path = self.resolve(token, name, type.type, rest[dot + 1..], "type");
	if (read && (path.length || path.address))
	{
		self.finish_member(token, &path, false, 0);
		return true;
	}
	if (!read && (path.length || path.address)) not_writable(token);
	self.hops(token, &path, 0);
	if (read)
	{
		self.emit_memory(MEMBER, token, path.offset, path.type);
		return true;
	}
	self.emit_memory(MEMBER_ADDR, token, path.offset, pointer_to(path.type));
	self.program.ops.push({ .kind = INTRINSIC, .token = token, .intrinsic = access });
	return true;
}
