module thrust;
import std::collections;

<*
 `#pragma atinit <name> [priority]` or `#pragma atexit …`, read where it is written and resolved after
 the file, with the names of that place: the function may be declared after it.
*>
struct PendingHook
{
	Token* pragma;
	Token* name;
	long   priority;
	Names  names;
}

const long DEFAULT_PRIORITY = 65535;

fn void Parser.hook(&self, Token* pragma, List{Token*}* arguments)
{
	if (arguments.len() == 0 || arguments.len() > 2 || (*arguments)[0].kind != WORD)
	{
		self.pragma_usage(pragma, arguments.len() ? (*arguments)[arguments.len() > 2 ? 2 : 0] : pragma, "`#pragma %s` expects %s", "a function name and an optional priority");
	}
	long priority = DEFAULT_PRIORITY;
	if (arguments.len() == 2) priority = self.hook_priority(pragma, (*arguments)[1]);
	self.hooks.push({ pragma, (*arguments)[0], priority, self.save_names() });
}

<*
 A number or an integer constant, from 0 to 65535.
*>
fn long Parser.hook_priority(&self, Token* pragma, Token* token)
{
	long? value = NOT_FOUND~;
	if (token.kind == INT) value = token.number;
	if (token.kind == WORD)
	{
		if (try symbol = self.find(token.text))
		{
			if (symbol.kind == CONST && symbol.type.is_int()) value = symbol.value;
		}
	}
	if (try value) if (value >= 0 && value <= DEFAULT_PRIORITY) return value;
	report(token, HOOK_PRIORITY, "the priority of `#pragma %s` should be a constant from 0 to 65535", pragma.text);
	help("write a number or the name of an integer constant; without a priority, it is 65535");
	abort_compilation();
}

<*
 Resolves the pragmas read so far; one that fails is dropped, so that the recovery goes on with the others.
*>
fn void Parser.resolve_hooks(&self)
{
	while (try hook = self.hooks.pop_first())
	{
		self.restore_names(hook.names);
		self.last = hook.name;
		Function* function = self.hook_function(&hook);
		self.restore_names({});
		if (hook.pragma.text == "keep")
		{
			if (function.kept) warn(hook.name, REPEATED_PRAGMA, "`%s` is already kept by `#pragma keep`", function.name);
			function.kept = true;
			continue;
		}
		bool exit = hook.pragma.text == "atexit";
		List{Hook}* hooks = exit ? &self.program.exits : &self.program.inits;
		foreach (other : *hooks)
		{
			if (other.function != function) continue;
			report(hook.name, HOOK_TWICE, "function `%s` is already registered with `#pragma %s`", function.name, hook.pragma.text);
			note(other.token.loc, "it is registered here");
			help("remove one of the pragmas: the function runs once");
			abort_compilation();
		}
		hooks.push({ function, hook.priority, hook.name });
	}
	self.restore_names({});
}

fn Function* Parser.hook_function(&self, PendingHook* hook)
{
	Token* name = hook.name;
	Function* function;
	if (try instance = self.generic_use(name) ?? self.method_use(name))
	{
		function = instance;
	}
	else
	{
		Symbol*? symbol = self.lookup(name.text);
		if (catch symbol) self.unknown_word(name, "function");
		if (symbol.kind == GENERIC) self.generic_without_types(name, symbol);
		if (symbol.kind != FUNCTION)
		{
			report(name, hook.pragma.text == "keep" ? KEEP_TARGET : HOOK_SIGNATURE, "`#pragma %s` %s a function, but `%s` is %s %s", hook.pragma.text, hook.pragma.text == "keep" ? "keeps" : "registers", name.text, article(symbol.kind.label), symbol.kind.label);
			if (symbol.token) note(symbol.token.loc, "`%s` is declared here", name.text);
			if (hook.pragma.text == "keep") help("name a function, as a call would: `#pragma keep helper`, `#pragma keep Point:show`, `#pragma keep max[int]`");
			abort_compilation();
		}
		self.refer(name, symbol);
		self.deprecation(name, symbol);
		function = symbol.function;
	}
	if (hook.pragma.text != "keep" && (function.signature.ins.len() || function.signature.outs.len()))
	{
		report(name, HOOK_SIGNATURE, "function `%s` is registered with `#pragma %s` and should have the signature `fn %s as`", function.name, hook.pragma.text, function.name);
		note(function.token.loc, "`%s` is declared here", function.name);
		help("the functions of `#pragma atinit` and `#pragma atexit` take no arguments and return nothing");
		abort_compilation();
	}
	return function;
}

<*
 The names that the compiler gives to `std/crt`, or to the start of a freestanding program: `thrust::main`
 calls the entry function, `thrust::init` and `thrust::fini` run the functions of `#pragma atinit` and
 `#pragma atexit`, and `thrust::argv` and `thrust::envp` hold the views of `#v` and `#e`.
*>
fn void Parser.declare_predefined(&self)
{
	Token* token = mem::tnew(Token, { .kind = WORD, .text = "thrust", .loc = { "<predefined>", 0, 0, 0 } });
	self.symbols.set("thrust", { .kind = NAMESPACE, .name = "thrust", .token = token, .text = "namespace thrust" });
	self.program.init = self.predefine_function("init", "fn thrust::init as");
	self.program.fini = self.predefine_function("fini", "fn thrust::fini as");
	self.predefine_function("main", "fn thrust::main -> int").signature.outs.push(INT);
	Symbol* view = self.symbol_of(pointer_to(self.slice_symbol(self.lookup("str")!!).type));
	foreach (String name : { "argv", "envp" })
	{
		String full = string::tformat("thrust::%s", name);
		self.symbols.set(full, { .kind = MEMORY, .name = full, .token = token, .size = 1, .declared = view, .space = "thrust", .global = string::tformat("thrust.%s", name), .text = string::tformat("alloc array str %s", full) });
	}
}

fn Function* Parser.predefine_function(&self, String name, String header)
{
	String full = string::tformat("thrust::%s", name);
	Token* token = mem::tnew(Token, { .kind = WORD, .text = full, .loc = { "<predefined>", 0, 0, 0 } });
	Function* function = mem::tnew(Function, { .token = token, .name = full, .export_name = string::tformat("thrust.%s", name) });
	self.symbols.set(full, { .kind = FUNCTION, .name = full, .token = token, .function = function, .space = "thrust", .text = header });
	return function;
}

<*
 The targets whose linker gives the bounds of `.init_array` and `.fini_array`.
*>
fn bool Target.elf(&self) => self.os != "macos" && self.os != "ios" && self.os != "windows" && !self.arch_name.starts_with("wasm");

<*
 The tables of `#pragma atinit` and `#pragma atexit`, and `thrust.fini`. A function of `atexit` goes through
 a wrapper that runs it once, even when the table is walked twice (by `thrust::fini`, then by the libc).
*>
fn void Unit.append_hooks(&self, DString* out)
{
	Program* program = self.program;
	foreach (i, hook : program.exits)
	{
		out.appendf("@thrust.exit.%d.done = internal global i1 false\n", i);
		out.appendf("define internal void @thrust.exit.%d() {\nentry:\n  %%done = load i1, ptr @thrust.exit.%d.done\n  br i1 %%done, label %%skip, label %%run\nrun:\n", i, i);
		out.appendf("  store i1 true, ptr @thrust.exit.%d.done\n  call void @%s()\n  br label %%skip\nskip:\n  ret void\n}\n\n", i, self.symbol(hook.function));
	}
	self.append_table(out, "llvm.global_ctors", program.inits, false);
	self.append_table(out, "llvm.global_dtors", program.exits, true);
	self.append_init(out);
	if (!self.options.library && self.target.elf())
	{
		// As the exit of the libc: the destructors of the C objects linked in run too, once.
		out.append("@__fini_array_start = extern_weak hidden global ptr\n@__fini_array_end = extern_weak hidden global ptr\n");
		out.append("@thrust.fini.done = internal global i1 false\n");
		out.append("define internal void @thrust.fini() {\nentry:\n  %done = load i1, ptr @thrust.fini.done\n  br i1 %done, label %out, label %start\n");
		out.append("start:\n  store i1 true, ptr @thrust.fini.done\n  br label %loop\n");
		out.append("loop:\n  %at = phi ptr [ @__fini_array_end, %start ], [ %previous, %body ]\n  %more = icmp ne ptr %at, @__fini_array_start\n  br i1 %more, label %body, label %out\n");
		out.append("body:\n  %previous = getelementptr ptr, ptr %at, i32 -1\n  %function = load ptr, ptr %previous\n  call void %function()\n  br label %loop\n");
		out.append("out:\n  ret void\n}\n\n");
		return;
	}
	// A library sees the table of the whole program, and the other targets have no bounds: the list of thrust.
	out.append("define internal void @thrust.fini() {\nentry:\n");
	foreach (i : exit_order(program.exits.array_view())) out.appendf("  call void @thrust.exit.%d()\n", i);
	out.append("  ret void\n}\n\n");
}

<*
 `thrust.init`: as the start of the libc, it walks `.init_array`, with the constructors of the C objects linked in.
*>
fn void Unit.append_init(&self, DString* out)
{
	if (!self.options.library && self.target.elf())
	{
		out.append("@__init_array_start = extern_weak hidden global ptr\n@__init_array_end = extern_weak hidden global ptr\n");
		out.append("define internal void @thrust.init() {\nentry:\n  br label %loop\n");
		out.append("loop:\n  %at = phi ptr [ @__init_array_start, %entry ], [ %next, %body ]\n  %more = icmp ne ptr %at, @__init_array_end\n  br i1 %more, label %body, label %out\n");
		out.append("body:\n  %function = load ptr, ptr %at\n  call void %function()\n  %next = getelementptr ptr, ptr %at, i32 1\n  br label %loop\nout:\n  ret void\n}\n\n");
		return;
	}
	out.append("define internal void @thrust.init() {\nentry:\n");
	foreach (i : init_order(self.program.inits.array_view())) out.appendf("  call void @%s()\n", self.symbol(self.program.inits[i].function));
	out.append("  ret void\n}\n\n");
}

fn void Unit.append_table(&self, DString* out, String table, List{Hook} hooks, bool exit)
{
	Function* first = exit ? null : self.program.arguments;
	if (!hooks.len() && !first) return;
	out.appendf("@%s = appending global [%d x { i32, ptr, ptr }] [", table, hooks.len() + (first ? 1 : 0));
	// The libc gives argc, argv and envp to the functions of `.init_array`, which `#pragma atinit` cannot take.
	if (first) out.appendf("{ i32, ptr, ptr } { i32 0, ptr @%s, ptr null }%s", self.symbol(first), hooks.len() ? ", " : "");
	foreach (i, hook : hooks)
	{
		String function = exit ? string::tformat("@thrust.exit.%d", i) : string::tformat("@%s", self.symbol(hook.function));
		out.appendf("%s{ i32, ptr, ptr } { i32 %d, ptr %s, ptr null }", i ? ", " : "", hook.priority, function);
	}
	out.append("]\n\n");
}

<*
 The order in which `.init_array` runs its functions: the lowest priority first, and for the same priority
 the first declared first.
*>
fn sz[] init_order(Hook[] hooks)
{
	sz[] order = mem::talloc_array(sz, hooks.len);
	foreach (i, &slot : order) *slot = i;
	for (sz i = 1; i < order.len; i++)
	{
		sz index = order[i];
		sz j = i;
		for (; j > 0 && hooks[order[j - 1]].priority > hooks[index].priority; j--) order[j] = order[j - 1];
		order[j] = index;
	}
	return order;
}

<*
 The order in which `.fini_array` runs its functions: the highest priority first, and for the same
 priority the last declared first.
*>
fn sz[] exit_order(Hook[] hooks)
{
	sz[] order = mem::talloc_array(sz, hooks.len);
	foreach (i, &slot : order) *slot = hooks.len - 1 - i;
	// An insertion sort keeps the order of the same priorities.
	for (sz i = 1; i < order.len; i++)
	{
		sz index = order[i];
		sz j = i;
		for (; j > 0 && hooks[order[j - 1]].priority < hooks[index].priority; j--) order[j] = order[j - 1];
		order[j] = index;
	}
	return order;
}

<*
 `#v` and `#e` read `thrust::argv` and `thrust::envp`, with their members: `#v.len`.
*>
fn bool Parser.arguments_word(&self, Token* token)
{
	String text = token.text;
	if (text == "#c")
	{
		report(token, REMOVED_WORD, "`#c` was removed: the arguments are the `array str` of `#v`");
		help("`#v.len` is their number, the name of the program included");
		abort_compilation();
	}
	if (text.len < 2 || text[0] != '#' || (text[1] != 'v' && text[1] != 'e') || (text.len > 2 && text[2] != '.')) return false;
	String name = string::tformat("thrust::%s%s", text[1] == 'v' ? "argv" : "envp", text[2..]);
	Token* word = mem::tnew(Token, *token);
	word.text = name;
	if (text.len > 2)
	{
		self.word(word);
		return true;
	}
	Token* read = mem::tnew(Token, *token);
	read.text = ",";
	self.word(word);
	self.word(read);
	return true;
}

<*
 The targets with a system to start the program: the others are freestanding.
*>
fn bool Target.hosted(&self) => self.os != "none";

fn Token*[] crt_words(String file)
{
	Loc place = { "<crt>", 0, 0, 0 };
	Token*[] words = mem::talloc_array(Token*, 2);
	words[0] = mem::tnew(Token, { .kind = KEYWORD, .keyword = INCLUDE, .text = "addin", .loc = place });
	words[1] = mem::tnew(Token, { .kind = STR, .text = string::tformat("\"%s\"", file), .str = file, .loc = place });
	return words;
}

fn Function* Parser.function_named(&self, String name)
{
	if (try symbol = self.lookup(name)) if (symbol.kind == FUNCTION) return symbol.function;
	return null;
}
