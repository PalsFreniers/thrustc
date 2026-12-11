module thrust;
import std::collections;

<*
 A value of an `asm` in a function: `int x`, `int n:rax`, or a result without a name, `ret`.
*>
struct AsmOperand
{
	Token*   token;
	String   name;
	String   register;  // Empty: the compiler chooses one.
	DataType type;
}

<*
 `asm <inputs> -> <results> uses <registers> as "line" … end`: the text has `$N` in place of the `{name}`,
 the results counting first, as LLVM numbers them.
*>
struct AsmBlock
{
	List{AsmOperand} ins;
	List{AsmOperand} outs;
	List{String}     uses;
	String           text;
	Signature        signature;
}

fn void bad_asm(Token* token, String fmt, args...) @noreturn
{
	report(token, ASM_SYNTAX, fmt, ...args);
	help("write `asm <type> <name> … -> <type> [<name>] … uses <register> … as \"<line>\" … end`, or `asm \"<line>\" … end` outside of a function");
	abort_compilation();
}

fn Token* Parser.asm_token(&self, Token* keyword, String missing)
{
	Token*? token = self.next();
	if (catch token) bad_asm(keyword, "the file ended inside `asm`, %s is missing", missing);
	return token;
}

fn void Parser.asm_block(&self, Token* keyword)
{
	if (!self.current) return self.module_asm(keyword);
	AsmBlock* block = mem::tnew(AsmBlock);
	List{AsmOperand}* side = &block.ins;
	while (true)
	{
		Token* token = self.asm_token(keyword, "`as`");
		if (token.kind == KEYWORD && token.keyword == AS) break;
		if (token.kind == KEYWORD && token.keyword == ARROW)
		{
			if (side == &block.outs) bad_asm(token, "`->` cannot be used twice in `asm`");
			side = &block.outs;
			continue;
		}
		// `uses` is a word only there: elsewhere it is a name like any other.
		if (token.kind == WORD && token.text == "uses")
		{
			while (true)
			{
				Token* register = self.asm_token(keyword, "`as`");
				if (register.kind == KEYWORD && register.keyword == AS) break;
				if (register.kind != WORD) bad_asm(register, "`uses` lists registers, but found %s", register.kind.label);
				block.uses.push(register.text);
			}
			break;
		}
		if (!is_type_start(token)) bad_asm(token, "expected a type, `->`, `uses` or `as` in `asm` but found %s", token.kind.label);
		self.asm_operand(block, side, token);
	}
	List{String} lines;
	while (true)
	{
		Token* token = self.asm_token(keyword, "`end`");
		if (token.kind == KEYWORD && token.keyword == END) break;
		if (token.kind != STR) bad_asm(token, "the text of `asm` is strings, one by line, but found %s", token.kind.label);
		lines.push(asm_template(block, token));
	}
	block.text = string::tjoin(lines.array_view(), "\n");
	foreach (operand : block.ins) block.signature.ins.push(operand.type);
	foreach (operand : block.outs) block.signature.outs.push(operand.type);
	self.program.ops.push({ .kind = ASM, .token = keyword, .block = block });
}

<*
 `<type> <name>[:<register>]`; a result may have no name, it is then `ret`.
*>
fn void Parser.asm_operand(&self, AsmBlock* block, List{AsmOperand}* side, Token* first)
{
	Symbol* type = self.type_expr(first);
	DataType value = type.type.base();
	// shortcut: one register of integer or address, floats and structs need other constraints, add them when a program needs them.
	if (type.members.len() != 1 || !(value.is_int() || value == BOOL || value.is_address()))
	{
		report(first, ASM_OPERAND, "a value of `asm` is an integer, a `bool` or a pointer, not `%s`", type.type.label());
		help("pass the members of a struct one by one, or the address of the value");
		abort_compilation();
	}
	bool input = side == &block.ins;
	Token* name = self.asm_token(first, "`as`");
	if (!input && !self.names_asm_result(name))
	{
		self.unread(name);
		self.check_asm_name(block, first, "ret");
		side.push({ first, "ret", "", type.type });
		return;
	}
	if (name.kind != WORD) bad_asm(name, "expected the name of the value after its type in `asm`, but found %s", name.kind.label);
	String text = name.text;
	String register;
	if (try colon = text.index_of_char(':'))
	{
		register = text[colon + 1..];
		text = text[:colon];
		if (!register.len) bad_asm(name, "a register is missing after `:` in `%s`", name.text);
	}
	if (!is_identifier(text)) bad_asm(name, "`%s` is not a valid name for a value of `asm`", text);
	self.check_asm_name(block, name, text);
	side.push({ name, text, register, type.type });
}

<*
 After the type of a result, the word is its name unless it starts another type.
*>
fn bool Parser.names_asm_result(&self, Token* token)
{
	if (token.kind != WORD) return false;
	if (token.text.contains(":")) return true;
	if (token.text == "array" || token.text == "uses" || self.names_generic_type(token.text)) return false;
	Symbol*? symbol = self.lookup(token.text);
	if (catch symbol) return true;
	return symbol.kind != TYPE && symbol.kind != GENERIC_TYPE;
}

fn void Parser.check_asm_name(&self, AsmBlock* block, Token* token, String name)
{
	foreach (operand : block.ins) if (operand.name == name) asm_name_twice(token, &operand);
	foreach (operand : block.outs) if (operand.name == name) asm_name_twice(token, &operand);
}

fn void asm_name_twice(Token* token, AsmOperand* first) @noreturn
{
	report(token, ASM_NAME, "the value `%s` is already named in this `asm`", first.name);
	note(first.token.loc, "it is named here");
	help("give each value its own name; a result without a name is `ret`");
	abort_compilation();
}

<*
 A line with `{name}` changed to the `$N` of LLVM: `$` becomes `$$`, `{{` and `}}` are braces.
*>
fn String asm_template(AsmBlock* block, Token* line)
{
	DString text;
	text.init(tmem);
	String source = line.str;
	for (sz i = 0; i < source.len; i++)
	{
		char c = source[i];
		if (c == '$')
		{
			text.append("$$");
			continue;
		}
		if ((c == '{' || c == '}') && i + 1 < source.len && source[i + 1] == c)
		{
			text.append_char(c);
			i++;
			continue;
		}
		if (c != '{')
		{
			text.append_char(c);
			continue;
		}
		sz? close = source[i..].index_of_char('}');
		if (catch close) bad_asm(line, "`{` opens a name that no `}` closes; write `{{` for a brace");
		String name = source[i + 1 : close - 1];
		sz? index = asm_index(block, name);
		if (catch index)
		{
			report(line, ASM_NAME, "`{%s}` names no value of this `asm`", name);
			List{String} names;
			foreach (operand : block.outs) names.push(operand.name);
			foreach (operand : block.ins) names.push(operand.name);
			if (names.len()) help("its values are `%s`", string::tjoin(names.array_view(), "`, `"));
			abort_compilation();
		}
		text.appendf("$%d", index);
		i += close;
	}
	return text.str_view();
}

fn sz? asm_index(AsmBlock* block, String name)
{
	foreach (i, operand : block.outs) if (operand.name == name) return i;
	foreach (i, operand : block.ins) if (operand.name == name) return block.outs.len() + i;
	return NOT_FOUND~;
}

<*
 `asm "line" … end` outside of a function: lines of the assembly of the module.
*>
fn void Parser.module_asm(&self, Token* keyword)
{
	while (true)
	{
		Token* token = self.asm_token(keyword, "`end`");
		if (token.kind == KEYWORD && token.keyword == END) return;
		if (token.kind != STR) bad_asm(token, "`asm` outside of a function holds strings, one by line, but found %s", token.kind.label);
		self.program.module_asm.push(token.str);
	}
}

fn bool Target.x86(&self) => self.arch == X64 || self.arch == X86;

<*
 The syntax of nasm: Intel without prefixes on x86, the only syntax elsewhere.
*>
fn void Unit.append_module_asm(&self, DString* out)
{
	if (!self.program.module_asm.len()) return;
	if (self.target.x86()) out.append("module asm \".intel_syntax noprefix\"\n");
	foreach (line : self.program.module_asm) out.appendf("module asm \"%s\"\n", escape(line));
	if (self.target.x86()) out.append("module asm \".att_syntax prefix\"\n");
	out.append("\n");
}

<*
 Always a side effect; the memory and the flags are changed, with the registers of `uses`.
*>
fn void Lowerer.inline_asm(&self, Op* op)
{
	AsmBlock* block = op.block;
	Cell[] arguments = self.pop_arguments(&block.signature, op.token, "asm");
	List{String} constraints;
	foreach (operand : block.outs) constraints.push(operand.register.len ? string::tformat("={%s}", operand.register) : "=r");
	foreach (operand : block.ins) constraints.push(operand.register.len ? string::tformat("{%s}", operand.register) : "r");
	foreach (register : block.uses) constraints.push(string::tformat("~{%s}", register));
	constraints.push("~{memory}");
	bool x86 = self.unit.target.x86();
	if (x86) constraints.push_all({ "~{dirflag}", "~{fpsr}", "~{flags}" });
	String code = string::tformat("asm sideeffect%s \"%s\", \"%s\"", x86 ? " inteldialect" : "", escape(block.text), string::tjoin(constraints.array_view(), ","));
	self.emit_indirect_call(code, &block.signature, arguments, op.token);
}
