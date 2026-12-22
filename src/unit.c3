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
	List{String}        tables;  // The tables of the models, `<model>|<type>`.
	List{String}        table_lines;  // Their definitions, emitted for the functions that are.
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
	DataType[] types = leaf_types(signature.outs.array_view());
	switch (types.len)
	{
		case 0:  return "void";
		case 1:  return self.parameter_type_first(types[0]);
		default: return self.struct_type(types);
	}
}

fn String Unit.struct_type(&self, DataType[] types)
{
	DString text;
	text.init(tmem);
	text.append("{ ");
	foreach (i, type : types)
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
		help("the program starts there without arguments, and its result is the exit status: use `#v` and `#e` for the command line and the environment");
		abort_compilation();
	}
}

<*
 The globals of `#v` and `#e`, that `std/crt` fills; a library reads those of the program.
*>
fn void Unit.append_arguments(&self, DString* out)
{
	foreach (String name : { "thrust.argv", "thrust.envp" })
	{
		// Weak in a library: the program has them, else a C program links it and `std/crt/library` fills them.
		out.appendf("@%s = %sglobal [2 x %s] zeroinitializer, align %d\n", name, self.options.library ? "weak " : "", self.word_type, self.program.word);
	}
	out.append("\n");
}

fn void Unit.append_declaration(&self, DString* out, Function* function)
{
	DString parameters;
	parameters.init(tmem);
	foreach (i, type : leaf_types(function.signature.ins.array_view()))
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
		// LLVM reads the value as unsigned: a negative one is its 64 bits.
		sz expression = self.node(string::tformat("!DIGlobalVariableExpression(var: !%d, expr: !DIExpression(DW_OP_constu, %d, DW_OP_stack_value))", variable, (ulong)constant.value));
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
	// Every function is lowered, which checks it, but only those that the program reaches are emitted.
	List{String} texts;
	texts.tinit();
	// The methods of generic structs add functions while the program is lowered.
	for (sz i = 0; i < program.functions.len(); i++)
	{
		Function* function = program.functions[i];
		String text;
		if (function.external)
		{
			DString declaration;
			declaration.tinit();
			unit.append_declaration(&declaration, function);
			text = declaration.str_view();
		}
		else if (!function.failed)
		{
			JmpBuf point;
			compilation.recovery = &point;
			if (!libc::setjmp(&point)) text = lower_function(&unit, function);
			compilation.recovery = null;
		}
		texts.push(text);
	}
	if (has_errors()) abort_compilation();
	unit.reach();
	foreach (i, function : program.functions)
	{
		if (function.external || function.reached)
		{
			functions.append(texts[i]);
			continue;
		}
		unit.unused(function);
	}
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
	unit.append_arguments(&out);
	foreach (i, bytes : unit.strings)
	{
		out.appendf("@str.%d = private unnamed_addr constant [%d x i8] c\"%s\", align 1\n", i, bytes.len, escape(bytes));
	}
	out.append(global_memory.str_view());
	out.append(functions.str_view());
	foreach (line : unit.declarations) out.appendf("\n%s", line);
	bool[] wanted = mem::temp_array(bool, unit.tables.len());
	foreach (function : program.functions) if (function.reached) foreach (table : function.tables) wanted[table] = true;
	foreach (i, line : unit.table_lines) if (wanted[i]) out.appendf("\n%s", line);
	out.append("\ndeclare void @llvm.dbg.declare(metadata, metadata, metadata)\ndeclare void @llvm.dbg.value(metadata, metadata, metadata)\n");
	unit.append_debug(&out);
	return out.str_view();
}

<*
 The functions that the program reaches from its roots: the entry, the exported and kept functions, the hooks and,
 in a library, its public functions.
*>
fn void Unit.reach(&self)
{
	Program* program = self.program;
	List{Function*} pending;
	pending.tinit();
	foreach (function : program.functions)
	{
		bool root = function.export_name.len || function.kept || function.test || (!self.options.library && function.name == program.entry);
		if (self.options.library && !function.is_private && !is_standard(function, self.options)) root = true;
		if (root) pending.push(function);
	}
	foreach (hook : program.inits) pending.push(hook.function);
	foreach (hook : program.exits) pending.push(hook.function);
	if (program.arguments) pending.push(program.arguments);
	while (try function = pending.pop())
	{
		if (function.reached) continue;
		function.reached = true;
		foreach (used : function.uses) pending.push(used);
	}
}

<*
 A function of the program itself that nothing reaches, which is not emitted: said once, outside of `thrust test`.
*>
fn void Unit.unused(&self, Function* function)
{
	if (function.failed || function.library || is_standard(function, self.options) || self.options.tests.len) return;
	// A file without the entry, such as one that another includes, opened alone in an editor: its functions serve others.
	if (!self.options.library && !self.program.find(self.program.entry)) return;
	// A method may be wanted by a model, and an instance is made by a use.
	String name = function.name;
	// An operator is a method of its type, that the syntax calls.
	if (name.starts_with("operator.")) return;
	foreach (i, c : name)
	{
		if (c == '[') return;
		if (c == ':' && (i + 1 == name.len || name[i + 1] != ':') && (i == 0 || name[i - 1] != ':')) return;
	}
	warn(function.token, UNUSED_FUNCTION, "the function `%s` is never used", function.name);
	help("call it, remove it, or keep it with `#pragma keep %s` when only an `asm` block or another program calls it", function.name);
}

fn bool is_standard(Function* function, Options* options) => function.name.starts_with("std::") || (function.token && in_library_file(function.token.loc.file, options.library_paths));
