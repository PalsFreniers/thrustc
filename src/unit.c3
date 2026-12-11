module thrust;
import std::collections, std::io::path, libc;

const long MEMORY_ALIGNMENT = 16;

struct Unit
{
	Program*            program;
	Options*            options;
	Target*             target;
	String              word_type;
	List{String}        strings;
	HashMap{String, sz} string_index;
	List{String}        nodes;
	HashMap{String, sz} node_ids;
	HashMap{String, sz} files;
	List{sz}            globals;
	List{String}        declarations;
}

fn void Unit.declare(&self, String line)
{
	foreach (existing : self.declarations) if (existing == line) return;
	self.declarations.push(line);
}

fn String Unit.ir_type(&self, DataType type) => ir_type(type, self.target.bits);

fn String Unit.symbol(&self, Function* function)
{
	if (!self.options.library && !function.external && function.name == self.program.entry) return "thrust.main";
	if (function.export_name.len) return function.export_name;
	// The instances of generic functions, `max[int]`, need a quoted name.
	foreach (c : function.name) if (!c.is_alnum() && c != '_' && c != '.' && c != '$' && c != '-') return string::tformat("\"%s\"", function.name);
	return function.name;
}

fn String Unit.parameter_type(&self, DataType type)
{
	String attribute = self.extension(type);
	return attribute.len ? string::tformat("%s %s", self.ir_type(type), attribute) : self.ir_type(type);
}

<*
 Integers narrower than 32 bits are extended by the caller, as in the C ABI.
*>
fn String Unit.extension(&self, DataType value)
{
	DataType type = value.base();
	if (type == BOOL) return "zeroext";
	if (type.is_int() && type.width(self.target.bits) < 32) return type.is_signed() ? "signext" : "zeroext";
	return "";
}

fn String Unit.parameter_type_first(&self, DataType type)
{
	String attribute = self.extension(type);
	return attribute.len ? string::tformat("%s %s", attribute, self.ir_type(type)) : self.ir_type(type);
}

fn String Unit.return_type(&self, Signature* signature)
{
	switch (signature.outs.len())
	{
		case 0:  return "void";
		case 1:  return self.parameter_type_first(signature.outs[0]);
		default: return self.struct_type(signature);
	}
}

fn String Unit.struct_type(&self, Signature* signature)
{
	DString text;
	text.init(tmem);
	text.append("{ ");
	foreach (i, type : signature.outs)
	{
		if (i) text.append(", ");
		text.append(self.ir_type(type));
	}
	text.append(" }");
	return text.str_view();
}

fn sz Unit.intern(&self, String bytes)
{
	if (try index = self.string_index.get(bytes)) return index;
	sz index = self.strings.len();
	self.strings.push(bytes);
	self.string_index.set(bytes, index);
	return index;
}

fn String escape(String bytes)
{
	DString text;
	text.init(tmem);
	foreach (byte : bytes)
	{
		if (byte >= 32 && byte < 127 && byte != '"' && byte != '\\')
		{
			text.append_char(byte);
		}
		else
		{
			text.appendf("\\%02X", byte);
		}
	}
	return text.str_view();
}

fn sz Unit.node(&self, String text)
{
	if (try id = self.node_ids.get(text)) return id;
	sz id = self.nodes.len();
	self.nodes.push(text);
	self.node_ids.set(text, id);
	return id;
}

fn sz Unit.file_node(&self, String file)
{
	if (try id = self.files.get(file)) return id;
	String absolute = file;
	if (try full = path::tnew(file)!!.absolute(tmem)) absolute = (String)full;
	sz id = self.node(string::tformat("!DIFile(filename: \"%s\", directory: \"%s\")", absolute.file_tbasename()!!, absolute.path_tdirname()!!));
	self.files.set(file, id);
	return id;
}

fn sz Unit.basic_node(&self, DataType type)
{
	long bits = type.bytes(self.program.word) * 8;
	if (type.base() == BOOL) return self.node("!DIBasicType(name: \"bool\", size: 8, encoding: DW_ATE_boolean)");
	if (type.base().is_address()) return self.node(string::tformat("!DIDerivedType(tag: DW_TAG_pointer_type, name: \"%s\", baseType: null, size: %d)", type.label(), bits));
	return self.node(string::tformat("!DIBasicType(name: \"%s\", size: %d, encoding: %s)", type.label(), bits, type.base().is_float() ? "DW_ATE_float" : (type.base().is_signed() ? "DW_ATE_signed" : "DW_ATE_unsigned")));
}

fn sz Unit.bytes_node(&self, long size)
{
	sz byte = self.node("!DIBasicType(name: \"byte\", size: 8, encoding: DW_ATE_unsigned)");
	sz range = self.node(string::tformat("!DISubrange(count: %d)", size));
	sz elements = self.node(string::tformat("!{!%d}", range));
	return self.node(string::tformat("!DICompositeType(tag: DW_TAG_array_type, baseType: !%d, size: %d, elements: !%d)", byte, size * 8, elements));
}

fn sz Unit.type_node(&self, Symbol* type)
{
	if (type.members.len() == 1 && !type.is_struct) return self.basic_node(type.members[0].type);
	return self.bytes_node(type.size);
}

fn sz Unit.location_node(&self, Token* token, sz scope, sz scope_file)
{
	sz file = self.file_node(token.loc.file);
	if (file != scope_file) scope = self.node(string::tformat("!DILexicalBlockFile(scope: !%d, file: !%d, discriminator: 0)", scope, file));
	return self.node(string::tformat("!DILocation(line: %d, column: %d, scope: !%d)", token.loc.line, token.loc.col, scope));
}

fn void check_entry(Program* program, String entry)
{
	JmpBuf point;
	compilation.recovery = &point;
	if (!libc::setjmp(&point)) check_signatures(program, entry);
	compilation.recovery = null;
}

fn void check_signatures(Program* program, String entry)
{
	Function* main = program.find(entry);
	if (!main && has_errors()) return; // its declaration may be the error
	if (!main)
	{
		report_at({ program.path, 1, 1, 0 }, NO_ENTRY, "the program has no function `%s` to start from", entry);
		help("define it with `fn %s -> int as 0 end`, or choose another function with `-e <name>`", entry);
		abort_compilation();
	}
	if (main.signature.ins.len() != 0 || main.signature.outs.len() != 1 || main.signature.outs[0] != INT)
	{
		report(main.token, ENTRY_SIGNATURE, "function `%s` should have the signature `fn %s -> int as`", entry, entry);
		help("the program starts there without arguments, and its result is the exit status: use `#c` and `#v` for the command line");
		abort_compilation();
	}
}

fn void Unit.append_entry(&self, DString* out)
{
	String t = self.word_type;
	out.appendf("@thrust.argc = global %s 0\n@thrust.argv = global ptr null\n\n", t);
	if (self.target.linux)
	{
		SyscallAbi abi = syscall_abi(self.target.arch);
		out.appendf("define void @thrust.start(ptr %%sp) {\nentry:\n  %%argc = load %s, ptr %%sp\n", t);
		out.appendf("  store %s %%argc, ptr @thrust.argc\n  %%argv = getelementptr i8, ptr %%sp, %s %d\n", t, t, self.program.word);
		out.append("  store ptr %argv, ptr @thrust.argv\n  call void @thrust.init()\n");
		out.appendf("  %%code = call %s @thrust.main()\n  call void @thrust.fini()\n", t);
		out.appendf("  call %s asm sideeffect \"%s\", \"={%s},{%s},{%s},%s\"(%s %d, %s %%code)\n  unreachable\n}\n", t, abi.instruction, abi.result, abi.registers[0], abi.registers[1], abi.clobbers, t, abi.exit_number, t);
		// As the start of the libc: the constructors of the C objects linked in run too.
		out.append("\n@__init_array_start = extern_weak hidden global ptr\n@__init_array_end = extern_weak hidden global ptr\n");
		out.append("define internal void @thrust.init() {\nentry:\n  br label %loop\n");
		out.append("loop:\n  %at = phi ptr [ @__init_array_start, %entry ], [ %next, %body ]\n  %more = icmp ne ptr %at, @__init_array_end\n  br i1 %more, label %body, label %out\n");
		out.append("body:\n  %function = load ptr, ptr %at\n  call void %function()\n  %next = getelementptr ptr, ptr %at, i32 1\n  br label %loop\nout:\n  ret void\n}\n");
		return;
	}
	int bits = self.target.bits;
	out.append("define i32 @main(i32 %argc, ptr %argv) {\nentry:\n");
	String argc = "%argc";
	if (bits != 32)
	{
		out.appendf("  %%wide = %s i32 %%argc to %s\n", bits > 32 ? "sext" : "trunc", t);
		argc = "%wide";
	}
	out.appendf("  store %s %s, ptr @thrust.argc\n  store ptr %%argv, ptr @thrust.argv\n", t, argc);
	out.appendf("  %%code = call %s @thrust.main()\n", t);
	String result = "%code";
	if (bits != 32)
	{
		out.appendf("  %%narrow = %s %s %%code to i32\n", bits > 32 ? "trunc" : "sext", t);
		result = "%narrow";
	}
	out.appendf("  ret i32 %s\n}\n", result);
	
}

fn void Unit.append_declaration(&self, DString* out, Function* function)
{
	DString parameters;
	parameters.init(tmem);
	foreach (i, type : function.signature.ins)
	{
		if (i) parameters.append(", ");
		parameters.append(self.parameter_type(type));
	}
	out.appendf("declare %s @%s(%s)\n", self.return_type(&function.signature), self.symbol(function), parameters.str_view());
}

fn void Unit.append_debug(&self, DString* out)
{
	Program* program = self.program;
	DString globals;
	globals.init(tmem);
	sz file = program.ops.len() ? self.file_node(program.ops[0].token.loc.file) : self.file_node("<internal>");
	foreach (constant : program.constants)
	{
		sz type = self.basic_node(constant.type);
		sz variable = self.node(string::tformat("distinct !DIGlobalVariable(name: \"%s\", scope: !0, file: !%d, line: %d, type: !%d, isLocal: true, isDefinition: true)",
			constant.name, self.file_node(constant.token.loc.file), constant.token.loc.line, type));
		sz expression = self.node(string::tformat("!DIGlobalVariableExpression(var: !%d, expr: !DIExpression(DW_OP_constu, %d, DW_OP_stack_value))", variable, constant.value));
		self.globals.push(expression);
	}
	foreach (i, expression : self.globals) globals.appendf("%s!%d", i ? ", " : "", expression);
	self.nodes[0] = string::tformat("distinct !DICompileUnit(language: DW_LANG_C11, file: !%d, producer: \"thrust\", isOptimized: false, runtimeVersion: 0, emissionKind: FullDebug, globals: !{%s})", file, globals.str_view());
	sz dwarf = self.node("!{i32 7, !\"Dwarf Version\", i32 4}");
	sz version = self.node("!{i32 2, !\"Debug Info Version\", i32 3}");
	out.append("\n!llvm.dbg.cu = !{!0}\n!llvm.module.flags = !{");
	out.appendf("!%d, !%d}\n", dwarf, version);
	foreach (i, node : self.nodes) out.appendf("!%d = %s\n", i, node);
}

fn String generate(Program* program, Options* options, Target* target)
{
	Unit unit = {
		.program = program, .options = options, .target = target,
		.word_type = string::tformat("i%d", target.bits),
	};
	unit.string_index.init(tmem);
	unit.node_ids.init(tmem);
	unit.files.init(tmem);
	unit.nodes.push("");
	DString functions;
	functions.init(tmem);
	// The methods of generic structs add functions while the program is lowered.
	for (sz i = 0; i < program.functions.len(); i++)
	{
		Function* function = program.functions[i];
		if (function.external)
		{
			unit.append_declaration(&functions, function);
		}
		else if (!function.failed)
		{
			JmpBuf point;
			compilation.recovery = &point;
			if (!libc::setjmp(&point)) functions.append(lower_function(&unit, function));
			compilation.recovery = null;
		}
	}
	if (has_errors()) abort_compilation();
	unit.append_hooks(&functions);
	DString global_memory;
	global_memory.init(tmem);
	if (program.memory > 0)
	{
		DString expressions;
		expressions.init(tmem);
		foreach (variable : program.globals)
		{
			sz type = variable.type ? unit.type_node(variable.type) : unit.bytes_node(variable.size);
			sz debug_variable = unit.node(string::tformat("distinct !DIGlobalVariable(name: \"%s\", scope: !0, file: !%d, line: %d, type: !%d, isLocal: true, isDefinition: true)",
				variable.name, unit.file_node(variable.token.loc.file), variable.token.loc.line, type));
			sz expression = unit.node(string::tformat("!DIGlobalVariableExpression(var: !%d, expr: !DIExpression(DW_OP_plus_uconst, %d))", debug_variable, variable.offset));
			expressions.appendf(", !dbg !%d", expression);
			unit.globals.push(expression);
		}
		global_memory.appendf("@mem = internal global [%d x i8] zeroinitializer, align %d%s\n\n", program.memory, MEMORY_ALIGNMENT, expressions.str_view());
	}
	DString out;
	out.init(tmem);
	out.appendf("; thrust\n");
	unit.append_module_asm(&out);
	if (!options.library)
	{
		if (target.linux)
		{
			out.appendf("module asm \".globl _start\\0A_start:\\0A  %s\"\n\n", syscall_abi(target.arch).start);
		}
	}
	else
	{
		out.appendf("@thrust.argc = external global %s\n@thrust.argv = external global ptr\n\n", unit.word_type);
	}
	foreach (i, bytes : unit.strings)
	{
		out.appendf("@str.%d = private unnamed_addr constant [%d x i8] c\"%s\", align 1\n", i, bytes.len, escape(bytes));
	}
	out.append(global_memory.str_view());
	out.append(functions.str_view());
	if (!options.library) unit.append_entry(&out);
	foreach (line : unit.declarations) out.appendf("\n%s", line);
	out.append("\ndeclare void @llvm.dbg.declare(metadata, metadata, metadata)\ndeclare void @llvm.dbg.value(metadata, metadata, metadata)\n");
	unit.append_debug(&out);
	return out.str_view();
}
