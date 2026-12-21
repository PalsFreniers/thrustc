module thrust;

fn void accepts(String source)
{
	test::@check(ir_of(source).len > 0, "%s", source);
}

fn void simple_main_is_accepted() @test
{
	accepts("fn main -> int as 0 end");
}

fn void calls_and_pointer_arithmetic_are_accepted() @test
{
	accepts("define .int .64 end define .ptr .64 end alloc any buf 8 end fn len ptr p -> int as p ,8 end fn main -> int as buf 1 + len buf buf - + end");
}

fn void branches_may_leave_the_same_stack() @test
{
	accepts("fn main -> int as 3 if true go 1 + elif false go 2 + else 3 + end end");
}

fn void runtime_branches_merge() @test
{
	String ir = ir_of("alloc any flag 8 end fn main -> int as 3 if flag ,64 0 != go 1 + else 2 + end end");
	test::@check(ir.contains("br i1"), "conditional branch");
	test::@check(ir.contains("br label %L"), "branch to the join point");
	test::@check(ir.contains("%s0.i64 = alloca i64"), "stack slot");
	test::@check(ir.contains("T"), "taken label");
}

fn void loops_keeping_the_stack_are_accepted() @test
{
	String ir = ir_of("fn main -> int as 0 during dup 10 < go 1 + end end");
	test::@check(ir.contains("icmp slt i64"), "comparison");
	test::@check(ir.contains("add i64"), "increment");
	test::@check(ir.contains("br label %L"), "back edge");
}

fn void early_return_is_accepted() @test
{
	accepts("fn main -> int as 1 if true go 2 + ret end 3 + end");
}

fn void bindings_take_the_type_of_the_stack() @test
{
	accepts("fn main -> int as 1 null true let any a any b any c in a b c _ _ _ end 4 @ptr peek ptr p in end @int end");
}

fn void casts_make_bindings_usable() @test
{
	accepts("fn main -> int as true @int let int flag in flag 1 + end end");
}

fn void externs_and_init_are_accepted() @test
{
	accepts("extern now -> int end fn init as end fn main -> int as now end");
}

fn void type_arguments_name_their_namespaces() @test
{
	accepts("namespace geo struct Point int x end end struct Box[T] T value end fn open Box[geo::Point] box -> int as box.value.x end fn main -> int as 0 end");
}

fn void types_come_first_where_a_type_is_written() @test
{
	// The function `n::str` hides no type: `str` is the type in the signatures and the casts of `n`.
	accepts("namespace n fn str str text -> str as text end fn ptr ptr p -> ptr as p @ptr end fn f -> uint as \"ab\" str let str s in s.len end end end fn main -> int as 0 end");
}

fn void known_values_are_folded() @test
{
	String ir = ir_of("fn main -> int as 2 3 + 4 * end");
	test::@check(ir.contains("ret i64 20"), "constant return");
	test::@check(!ir.contains("add i64"), "no instruction left");
}

fn void unknown_values_become_instructions() @test
{
	String ir = ir_of("define .int .64 end fn id int n -> int as n end fn main -> int as 5 id 3 + 2 * 7 - end");
	foreach (String text : { "call i64 @id(i64 5)", "add i64", "mul i64", "sub i64" }) test::@check(ir.contains(text), "%s", text);
}

fn void constant_conditions_prune_branches() @test
{
	String ir = ir_of("fn main -> int as if false go \"dead\" 1 2 + + else 7 end end");
	test::@check(!ir.contains("c\"dead\""), "the dead string is not emitted");
	test::@check(ir.contains("store i64 7"), "else branch");
	String live = ir_of("fn main -> int as if true go 7 else \"dead\" 1 2 + + end end");
	test::@check(!live.contains("c\"dead\""), "dead else branch");
	test::@check(live.contains("store i64 7"), "then branch");
}

fn void typeis_selects_by_type() @test
{
	String ir = ir_of(
		"define .int .64 end define pick peek any v in if istype v int go v @int 1 + elif istype v ptr go v @int 2 + else 3 end end end "
		"alloc any m 4 end fn main -> int as 10 pick _ _ m pick _ _ 0 end");
	test::@check(ir.contains("ptrtoint"), "the pointer branch only exists for the pointer");
	test::@check(ir.contains("ret i64 0"), "main returns");
}

fn void typeis_skips_branches_that_cannot_type_check() @test
{
	accepts("fn main -> int as 5 let any n in if istype n ptr go n ,8 _ end end 0 end");
}

fn void static_assert_on_typed_bindings() @test
{
	accepts("fn main -> int as 5 let int n in static_assert \"int\" istype n int end end 0 end");
}

fn void static_assert_on_any_bindings() @test
{
	accepts("fn main -> int as 5 let any n in static_assert \"int\" istype n int end end 0 end");
	accepts("fn main -> int as 5 null let any a any b in static_assert \"types\" istype a int istype b ptr & end static_assert \"not\" istype a ptr ! end end 0 end");
	accepts("fn main -> int as 5 let any n in static_assert \"strings\" \"a\" \"a\" = istype n int & end end 0 end");
	accepts("fn main -> int as 5 let any n in static_assert \"consts\" sizeof int 8 = istype n int & end end 0 end");
}

fn void static_assert_follows_shadowing() @test
{
	accepts("fn main -> int as 5 let any n in null let any n in static_assert \"inner\" istype n ptr end end static_assert \"outer\" istype n int end end 0 end");
}

fn void static_assert_in_macros_sees_each_use() @test
{
	accepts("define check peek any v in static_assert \"known\" istype v int istype v ptr | end end end fn main -> int as 1 check _ null check _ 0 end");
}

fn void static_assert_in_unreachable_code_is_not_evaluated() @test
{
	accepts("fn main -> int as 5 let any n in if false go static_assert \"never\" istype n ptr end end end 0 end");
}

fn void static_assert_in_loops_is_evaluated_once() @test
{
	accepts("fn main -> int as 0 during dup 3 < go let any i in static_assert \"counter\" istype i int end i 1 + end end end");
}

fn void static_assert_on_struct_bindings() @test
{
	accepts("struct P int x int y end fn main -> int as 1 2 let P p in static_assert \"struct\" istype p P end end 0 end");
}

fn void calls_follow_signatures() @test
{
	String ir = ir_of("define .int .64 end define .bool .8 end fn flag int a -> bool as a 0 > end fn pair int a int b -> int int as a b end fn main -> int as 1 flag _ 2 3 pair + end");
	test::@check(ir.contains("define zeroext i1 @flag(i64 %p0)"), "bool result");
	test::@check(ir.contains("define { i64, i64 } @pair(i64 %p0, i64 %p1)"), "pair result");
	test::@check(ir.contains("call zeroext i1 @flag(i64 1)"), "bool call");
	test::@check(ir.contains("insertvalue { i64, i64 } undef"), "pair building");
	test::@check(ir.contains("extractvalue { i64, i64 }"), "pair splitting");
}

fn void bool_parameters_are_zero_extended() @test
{
	String ir = ir_of("define .bool .8 end fn f bool b -> as end fn main -> int as true f 0 end");
	test::@check(ir.contains("@f(i1 zeroext %p0)"), "signature");
	test::@check(ir.contains("call void @f(i1 zeroext true)"), "call");
}

fn void frames_are_allocated_on_entry() @test
{
	String ir = ir_of("fn f int a int b -> as alloc any l 16 end end fn main -> int as 1 2 f 0 end");
	test::@check(ir.contains("%frame = alloca [16 x i8], align 16"), "frame");
	test::@check(!ir_of("fn main -> int as 0 end").contains("%frame"), "no frame without locals");
}

fn void globals_are_one_block() @test
{
	String ir = ir_of("alloc any a 8 end alloc any b 8 end fn main -> int as a ,8 b ,8 + end");
	test::@check(ir.contains("@mem = internal global [16 x i8] zeroinitializer, align 16"), "block");
	test::@check(ir.contains("getelementptr (i8, ptr @mem, i64 8)"), "second variable");
}

fn void strings_are_pooled_and_escaped() @test
{
	String ir = ir_of("fn main -> int as \"a\\n\" \"a\\n\" \"b\" \"b\"C _ _ _ _ _ _ _ 0 end");
	test::@check(ir.contains("@str.0 = private unnamed_addr constant [2 x i8] c\"a\\0A\""), "escaped newline");
	test::@check(ir.contains("@str.1 = private unnamed_addr constant [1 x i8] c\"b\""), "second string");
	test::@check(ir.contains("@str.2 = private unnamed_addr constant [2 x i8] c\"b\\00\""), "C string with its terminator");
	test::@check(!ir.contains("@str.3"), "no duplicate");
}

fn void memory_access_uses_unaligned_widths() @test
{
	String ir = ir_of("alloc any m 8 end fn main -> int as 5 m .16 m ,32 m ,8 + end");
	foreach (String text : { "store i16", "load i32", "load i8", "zext i8", "zext i32", "align 1" }) test::@check(ir.contains(text), "%s", text);
}

fn void word_size_changes_the_types() @test
{
	Target* x86 = find_target("linux-x86");
	String ir = ir_of("alloc any m 4 end fn main -> int as m 2 + @int 3 << end", x86);
	test::@check(ir.contains("define i32 @thrust.main()"), "32-bit result");
	test::@check(ir.contains("getelementptr i8, ptr"), "pointer arithmetic");
	test::@check(ir.contains("shl i32"), "shift");
	test::@check(!ir.contains("i64"), "no 64-bit values on a 32-bit target");
}

fn void shifts_are_masked() @test
{
	String ir = ir_of("define .int .64 end alloc any n 8 end fn main -> int as 1 n ,64 << end");
	test::@check(ir.contains("and i64"), "count is masked");
	test::@check(ir.contains("shl i64"), "shift");
}

fn void pointer_arithmetic_and_casts() @test
{
	String ir = ir_of("alloc any m 8 end fn main -> int as m m 4 + - m @int + end");
	foreach (String text : { "ptrtoint", "sub i64", "getelementptr", "add i64" }) test::@check(ir.contains(text), "%s", text);
}

fn void linux_executables_start_in_the_standard_library() @test
{
	String ir = ir_of("fn main -> int as 0 end", crt: true);
	foreach (String text : { ".globl _start", "define void @thrust_crt_start(", "call void @thrust.init()", "call i64 @thrust.main()", "call void @thrust.fini()", "@thrust.argv = global [2 x i64] zeroinitializer", "syscall" })
	{
		test::@check(ir.contains(text), "%s", text);
	}
	test::@check(!ir.contains("define i64 @main"), "the entry function is renamed");
	test::@check(!ir_of("fn main -> int as 0 end").contains(".globl _start"), "--freestanding leaves the start out");
	test::@check(!ir_of("fn main -> int as 0 end", find_target("elf-x64"), crt: true).contains(".globl _start"), "no system, no start");
}

fn void entry_stubs_per_architecture() @test
{
	String[] expected = { "linux-x86", "int $$0x80", "linux-aarch64", "svc #0", "linux-riscv64", "ecall", "linux-riscv32", "ecall" };
	for (sz i = 0; i < expected.len; i += 2)
	{
		String ir = ir_of("fn main -> int as 0 end", find_target(expected[i]), crt: true);
		test::@check(ir.contains(expected[i + 1]), "%s", expected[i]);
	}
}

fn void syscalls_use_the_architecture_registers() @test
{
	String x64 = ir_of("fn main -> int as 1 2 3 4 call3 end");
	test::@check(x64.contains("\"={rax},{rax},{rdi},{rsi},{rdx},~{rcx},~{r11},~{memory}\"(i64 4, i64 3, i64 2, i64 1)"), "x86-64");
	String arm = ir_of("fn main -> int as 1 2 3 4 call3 end", find_target("linux-aarch64"));
	test::@check(arm.contains("\"={x0},{x8},{x0},{x1},{x2},~{memory}\"(i64 4, i64 3, i64 2, i64 1)"), "aarch64");
	String x86 = ir_of("fn main -> int as 1 2 3 4 5 6 7 call6 end", find_target("linux-x86"));
	test::@check(x86.contains("{eax},{ebx},{ecx},{edx},{esi},{edi},{ebp}"), "six arguments on x86");
}

fn void hosted_targets_get_a_c_main() @test
{
	String ir = ir_of("fn main -> int as 3 end", find_target("macos-aarch64"), crt: true);
	test::@check(ir.contains("define i32 @main(i32 "), "C entry point");
	test::@check(ir.contains("call i64 @thrust.main()"), "calls the entry function");
	test::@check(ir.contains("call ptr @malloc("), "the views in the heap");
	test::@check(!ir.contains("_start"), "the system provides the start");
	test::@check(!ir_of("fn main -> int as 3 end", find_target("wasm32"), crt: true).contains("@main("), "no system, no start");
}

fn void libraries_have_no_entry_point() @test
{
	String ir = ir_of("extern far -> end fn near as far end", find_target("linux-x64"), true);
	foreach (String text : { "declare void @far()", "define void @near()", "@thrust.argv = weak global [2 x i64]", "@thrust.envp = weak global [2 x i64]" })
	{
		test::@check(ir.contains(text), "%s", text);
	}
	test::@check(!ir.contains("_start"), "no start");
	test::@check(!ir.contains("thrust.main"), "no entry function");
	String filled = ir_of("fn near as end", find_target("linux-x64"), true, crt: true);
	test::@check(filled.contains("{ i32 0, ptr @\"std::crt::arguments\", ptr null }"), "the arguments of a C program first in .init_array");
	test::@check(filled.contains("define weak void @\"std::crt::arguments\"("), "the standard library is weak");
	test::@check(!filled.contains("define weak void @near("), "the functions of the library are not");
}

fn void arguments_come_from_globals() @test
{
	String ir = ir_of("fn main -> int as #v.len #e.len + @int end");
	test::@check(ir.contains("load i64, ptr @thrust.argv"), "argv");
	test::@check(ir.contains("load i64, ptr @thrust.envp"), "envp");
}

fn void debug_information_takes_negative_constants() @test
{
	String ir = ir_of("const LOW -100 end fn main -> int as LOW end");
	test::@check(ir.contains("DW_OP_constu, 18446744073709551516, DW_OP_stack_value"), "LLVM only reads unsigned values");
}

fn void debug_information_describes_the_program() @test
{
	String ir = ir_of("define .int .64 end const LIMIT 5 end alloc any store 8 end fn f int n -> as alloc any local 4 end 3 let int x in x _ end end fn main -> int as 1 f 0 end");
	foreach (String text : {
		"!llvm.dbg.cu = !{!0}", "distinct !DICompileUnit", "distinct !DISubprogram(name: \"f\"", "DILocalVariable(name: \"n\"", "DILocalVariable(name: \"local\"",
		"DILocalVariable(name: \"x\"", "@llvm.dbg.declare(metadata ptr %frame", "@llvm.dbg.value(metadata i64 3", "DIGlobalVariable(name: \"store\"", "DIGlobalVariable(name: \"LIMIT\"",
		"DW_OP_constu, 5, DW_OP_stack_value", "DW_OP_plus_uconst", "!llvm.module.flags", "!dbg !" })
	{
		test::@check(ir.contains(text), "%s", text);
	}
}

fn void locations_from_other_files_use_lexical_blocks() @test
{
	Program program = parse_text("fn main -> int as 0 end");
	Token* foreign = program.ops[2].token.like(WORD, "x");
	foreign.loc.file = "other.thrt";
	Options options = default_options();
	program.ops[2].token = foreign;
	String ir = generate(&program, &options, find_target("linux-x64"));
	test::@check(ir.contains("DILexicalBlockFile"), "lexical block");
	test::@check(ir.contains("filename: \"other.thrt\""), "other file");
}

fn void flow_graph_lists_nodes_and_edges() @test
{
	Program program = parse_text("fn f as true if true go end end");
	String dot = flow_graph(&program);
	foreach (String text : { "digraph Program {", "Node_0 [label=\"f\"]", "Node_0 -> Node_1;", "[label=true]", "[label=false style=dashed]", "[label=halt]" })
	{
		test::@check(dot.contains(text), "%s", text);
	}
}

fn void helpers_quote_and_name_outputs() @test
{
	test::eq(quote("plain-1.2/x"), "plain-1.2/x");
	test::eq(quote("with space"), "'with space'");
	test::eq(quote("it's"), "'it'\"'\"'s'");
	test::eq(quote(""), "''");
	Options options;
	test::eq(output_base(&options, "dir/prog.thrt"), "dir/prog");
	test::eq(output_base(&options, "prog.thrt"), "./prog");
	options.output = "out/renamed";
	test::eq(output_base(&options, "dir/prog.thrt"), "out/renamed");
	options.output = "build";
	test::eq(output_base(&options, "dir/prog.thrt"), "build/prog");
}

fn void optimization_flags_map_to_c3c() @test
{
	foreach (String level : { "-O0", "-O1", "-O2", "-O3", "-O4", "-O5", "-Os", "-Oz" }) test::eq(optimization_flag(level), level);
	test::eq(optimization_flag("-Osize"), "-Os");
	test::eq(optimization_flag("-Ofast"), "-O5");
	test::eq(optimization_flag("-O6"), "");
	test::eq(optimization_flag("prog.thrt"), "");
}

fn void targets_describe_their_architecture() @test
{
	test::@check(find_target("nowhere") == null, "unknown target");
	Target* x64 = find_target("linux-x64");
	test::eq(x64.bits, 64);
	test::@check(x64.linux, "linux");
	test::eq(find_target("linux-riscv32").bits, 32);
	test::eq(find_target("linux-x86").arch, Arch.X86);
	test::@check(!find_target("windows-x64").linux, "windows is not linux");
	test::eq(find_target("elf-avr").bits, 16);
	foreach (i, target : TARGETS)
	{
		foreach (j, other : TARGETS) if (i != j) test::@check(target.name != other.name, "%s is unique", target.name);
	}
	test::@check(find_target(host_target_name()) != null, "the host is a known target");
}

fn void pragmas_become_function_attributes() @test
{
	String ir = ir_of("#pragma inline\nfn hot as end\n#pragma noinline\nfn cold as end\n#pragma internal\nfn local as end\nfn main -> int as hot cold local 0 end");
	test::@check(ir.contains("define void @hot() alwaysinline !dbg"), "alwaysinline");
	test::@check(ir.contains("define void @cold() noinline !dbg"), "noinline");
	test::@check(ir.contains("define internal void @local()"), "internal linkage");
}

fn void export_names_the_symbol() @test
{
	String ir = ir_of("define .int .64 end\n#pragma export \"exported_name\"\nfn add int a -> as end\n#pragma export \"puts\"\nextern raw int n -> end", find_target("linux-x64"), true);
	test::@check(ir.contains("define void @exported_name("), "definition");
	test::@check(ir.contains("declare void @puts(i64)"), "declaration");
	String calls = ir_of("define .int .64 end\n#pragma export \"puts\"\nextern raw int n -> end fn main -> int as 1 raw 0 end");
	test::@check(calls.contains("call void @puts(i64 1)"), "calls use the symbol");
}

fn void namespaces_keep_the_names_of_the_pragmas() @test
{
	String source = "define .int .64 end\nnamespace lib\n"
		"  #pragma export \"lib_add\"\n  fn add int a -> int as a 1 + end\n"
		"  fn plain int a -> int as a end\n"
		"  extern puts int n -> end\n"
		"  #pragma export \"write\"\n  extern raw int n -> end\n"
		"end\n"
		"fn main -> int as 1 lib::add lib::plain lib::puts 2 lib::raw 0 end";
	String ir = ir_of(source);
	test::@check(ir.contains("define i64 @lib_add("), "an exported function has the name of the pragma");
	test::@check(ir.contains("call i64 @lib_add(i64 1)"), "calls use the exported name");
	test::@check(ir.contains("define internal i64 @\"lib::plain\"(") || ir.contains("define i64 @\"lib::plain\"("), "other functions are named with their namespace");
	test::@check(ir.contains("declare void @puts(i64)"), "an extern keeps its C name");
	test::@check(ir.contains("declare void @write(i64)") && ir.contains("call void @write(i64 2)"), "an imported extern has the name of the pragma");
	test::@check(!ir.contains("@\"lib::puts\"") && !ir.contains("@\"lib::raw\"") && !ir.contains("@\"lib::add\""), "no symbol of the IR has the thrust name of an export or an import");
	test::@check(ir.contains("DISubprogram(name: \"lib::add\""), "the debugger shows the thrust name");
}

fn void the_entry_pragma_renames_the_entry_function() @test
{
	String ir = ir_of("#pragma entry run\nfn main -> int as 1 end\nfn run -> int as main 6 + end");
	test::@check(ir.contains("define i64 @thrust.main()"), "entry");
	test::@check(ir.contains("define i64 @main()"), "the other function keeps its name");
}

fn void predefined_strings_are_ordinary_strings_in_code() @test
{
	String ir = ir_of("fn main -> int as ARCH _ _ TARGET _ _ 0 end");
	test::@check(ir.contains("c\"x64\""), "ARCH");
	test::@check(ir.contains("c\"linux-x64\""), "TARGET");
	String arm = ir_of("fn main -> int as ARCH _ _ 0 end", find_target("linux-aarch64"));
	test::@check(arm.contains("c\"aarch64\""), "ARCH on another target");
}

fn void string_constants_are_ordinary_strings_in_code() @test
{
	String ir = ir_of("const GREETING \"hi\\n\" end fn main -> int as GREETING _ _ 0 end");
	test::@check(ir.contains("c\"hi\\0A\""), "constant text");
	test::@check(!ir.contains("DIGlobalVariable(name: \"GREETING\""), "string constants have no debug variable");
}

fn void empty_macros_expand_to_nothing() @test
{
	Program program = parse_text("define nothing end 1 nothing nothing 2");
	test::eq(program.ops.len(), 2);
}

fn void conditional_code_changes_the_generated_ir() @test
{
	String x64 = ir_of("fn main -> int as\n#if BITS 64 =\n64\n#else\n32\n#end\nend");
	test::@check(x64.contains("store i64 64") || x64.contains("ret i64 64"), "64-bit branch");
	String x86 = ir_of("fn main -> int as\n#if BITS 64 =\n64\n#else\n32\n#end\nend", find_target("linux-x86"));
	test::@check(x86.contains("ret i32 32"), "32-bit branch");
}

fn void pragmas_fill_the_tables_of_the_start_and_the_exit() @test
{
	String source = "fn a as end fn b as end\n#pragma atinit a\n#pragma atexit b 7\nfn main -> int as 0 end";
	String ir = ir_of(source);
	foreach (String text : { "@llvm.global_ctors = appending global [1 x { i32, ptr, ptr }] [{ i32, ptr, ptr } { i32 65535, ptr @a, ptr null }]",
		"@llvm.global_dtors = appending global [1 x { i32, ptr, ptr }] [{ i32, ptr, ptr } { i32 7, ptr @thrust.exit.0, ptr null }]",
		"call void @b()", "@__fini_array_end", "@__init_array_start" })
	{
		test::@check(ir.contains(text), "%s", text);
	}
	// A library sees the table of the whole program: its `thrust::fini` calls its own functions.
	String library = ir_of("fn b as end fn c as end\n#pragma atexit b 7\n#pragma atexit c\nfn f as thrust::fini end", find_target("linux-x64"), true);
	test::@check(library.contains("define internal void @thrust.fini() {\nentry:\n  call void @thrust.exit.1()\n  call void @thrust.exit.0()\n"), "direct calls");
	test::@check(!library.contains("@__fini_array_end"), "no bounds");
	test::@check(library.contains("call void @thrust.fini()"), "call");
}

fn void exit_order_follows_the_priorities() @test
{
	Hook[*] hooks = { { null, 65535, null }, { null, 200, null }, { null, 65535, null }, { null, 300, null } };
	sz[] order = exit_order(&hooks);
	test::@check(order.len == 4 && order[0] == 2 && order[1] == 0 && order[2] == 3 && order[3] == 1, "order");
}

fn void only_linux_x86_asks_for_sse2() @test
{
	String source = "fn main -> int as 0 end";
	test::@check(ir_of(source, find_target("linux-x86")).contains("\"target-features\"=\"+sse2\""), "linux-x86");
	test::@check(!ir_of(source, find_target("elf-x86")).contains("target-features"), "elf-x86");
	test::@check(!ir_of(source).contains("target-features"), "linux-x64");
}

fn void models_without_methods_have_no_tables() @test
{
	String ir = ir_of("addin \"std/option\"\nmodel Any has end\nfn f va_list args -> int as 0 args :as[Any] :is_some @int end\nfn main -> int as va_init 1 end f end");
	test::@check(ir.contains("define i64 @f("), "the function is emitted");
	test::@check(!ir.contains("@model."), "the entry of the va_list is the table: no table, no switch on the types");
}

fn void unused_functions_are_left_out() @test
{
	String ir = ir_of("fn used -> int as 1 end\nfn unused -> int as 2 end\n#pragma keep kept\nfn kept -> int as 3 end\nfn main -> int as used end");
	test::@check(ir.contains("define i64 @used()"), "a called function is emitted");
	test::@check(!ir.contains("@unused"), "a function that nothing reaches is left out");
	test::@check(ir.contains("define i64 @kept()"), "a function of `#pragma keep` is emitted");
}

fn void libraries_keep_their_public_functions() @test
{
	String ir = ir_of("namespace lib\n  fn api -> int as 1 end\n  private fn helper -> int as 2 end\n  private fn inner -> int as 3 end\n  fn other -> int as inner end\nend", library: true);
	test::@check(ir.contains("define i64 @\"lib::api\"()") && ir.contains("define i64 @\"lib::other\"()"), "the public functions are emitted");
	test::@check(ir.contains("define i64 @\"lib::inner\"()"), "a private function that they call is emitted");
	test::@check(!ir.contains("@\"lib::helper\""), "a private function that nothing calls is left out");
}
