module thrust;
import std::collections;

fn Program parse_with(String source, String target = "linux-x64", String... defines)
{
	Options options = default_options(target);
	foreach (define : defines) options.defines.push(define);
	return parse_text(source, target, &options);
}

fn long[] values_of(Program* program)
{
	List{long} values;
	foreach (op : program.ops) if (op.kind == OpKind.PUSH) values.push(op.operand);
	return values.array_view();
}

fn void expect_values(String source, long... expected)
{
	Program program = parse_text(source);
	long[] actual = values_of(&program);
	test::eq(actual.len, expected.len);
	foreach (i, value : expected) test::eq(actual[i], value);
}

fn void conditionals_select_a_branch() @test
{
	expect_values("#if true\n1\n#else\n2\n#end\n3", 1, 3);
	expect_values("#if false\n1\n#else\n2\n#end\n3", 2, 3);
	expect_values("#if false\n1\n#end\n3", 3);
}

fn void elif_chains_take_the_first_true_branch() @test
{
	expect_values("#if false\n1\n#elif false\n2\n#elif true\n3\n#elif true\n4\n#else\n5\n#end", 3);
	expect_values("#if false\n1\n#elif false\n2\n#else\n5\n#end", 5);
	expect_values("#if true\n1\n#elif true\n2\n#else\n5\n#end", 1);
}

fn void conditionals_nest() @test
{
	expect_values("#if true\n1\n#if false\n2\n#else\n3\n#if true\n4\n#end\n#end\n5\n#else\n6\n#end\n7", 1, 3, 4, 5, 7);
	expect_values("#if false\n1\n#if true\n2\n#else\n3\n#end\n4\n#elif true\n5\n#end", 5);
	expect_values("#if false\n#if true\n#else\n#end\n#end\n8", 8);
}

fn void skipped_branches_are_not_lexed() @test
{
	expect_values("#if false\n\"an unclosed string\n'x\n$$$ 99999999999999999999999 @@\n#else\n1\n#end", 1);
	expect_values("#if true\n1\n#else\n\"an unclosed string\n#end", 1);
}

fn void later_conditions_are_not_evaluated_once_a_branch_is_taken() @test
{
	expect_values("#if true\n1\n#elif nonsense 3 +\n2\n#elifdef\n#end", 1);
	expect_values("#if false\n1\n#elif true\n2\n#elif 5\n3\n#end", 2);
}

fn void directives_may_be_indented() @test
{
	expect_values("   #if true\n\t1\n  #else\n2\n \t#end", 1);
}

fn void directives_need_the_start_of_a_line() @test
{
	Program program = parse_text("fn f as 1 #c _ _ end");
	test::eq(program.ops[program.ops.len() - 4].intrinsic, Intrinsic.ARGC);
}

fn void argument_words_stay_words_at_the_start_of_a_line() @test
{
	Program program = parse_text("fn f as\n#c\n#v\n_ _ end");
	test::eq(program.ops[2].intrinsic, Intrinsic.ARGC);
	test::eq(program.ops[3].intrinsic, Intrinsic.ARGV);
}

fn void hashes_in_strings_are_not_directives() @test
{
	Program program = parse_text("\"first\n#end\nlast\"");
	test::eq(program.ops.len(), 1);
	test::eq(program.ops[0].text, "first\n#end\nlast");
}

fn void lines_are_counted_through_skipped_regions() @test
{
	Program program = parse_text("#if false\nx\ny\n#end\n7");
	test::eq(program.ops[0].token.loc.line, 5);
	Program nested = parse_text("1\n#if true\n#if false\n\n\n#else\n\n8\n#end\n#end\n9");
	test::eq(nested.ops[1].token.loc.line, 8);
	test::eq(nested.ops[2].token.loc.line, 11);
}

fn void directives_work_at_the_end_of_the_file() @test
{
	expect_values("1\n#if true\n2\n#end", 1, 2);
	expect_values("1\n#if false\n#else\n3\n#end", 1, 3);
	expect_values("#if true\n#end", );
}

fn void carriage_returns_are_accepted() @test
{
	expect_values("#if true\r\n1\r\n#else\r\n2\r\n#end\r\n3", 1, 3);
}

fn void directives_work_inside_functions_and_macros() @test
{
	expect_values("fn f as\n#if BITS 64 =\n64\n#else\n32\n#end\n_ end", 64);
	expect_values("define pick\n#if BITS 64 =\n64\n#else\n32\n#end\nend\npick pick", 64, 64);
	expect_values("define wrap 1\n#if true\n2\n#end\n3 end wrap", 1, 2, 3);
}

fn void conditions_expand_macros() @test
{
	expect_values("define is_big BITS 32 > end\n#if is_big\n1\n#else\n2\n#end", 1);
	expect_values("const LIMIT 4 end\n#if LIMIT 2 * 8 =\n1\n#end", 1);
	expect_values("#if ARCH \"x64\" = BITS 64 = &\n1\n#end", 1);
	expect_values("#if ARCH \"x64\" = ARCH \"x86\" = |\n1\n#end\n#if ARCH \"x64\" = !\n2\n#end", 1);
}

fn void ifdef_sees_every_kind_of_symbol() @test
{
	String source = "fn f as end define m 1 end const C 1 end struct S int x end alias int as A alloc any a 4 end extern e -> end\n";
	String[] names = { "f", "m", "C", "S", "A", "a", "e", "int", "ARCH" };
	foreach (name : names)
	{
		expect_values(string::tformat("%s#ifdef %s\n1\n#else\n2\n#end", source, name), 1);
		expect_values(string::tformat("%s#ifndef %s\n1\n#else\n2\n#end", source, name), 2);
	}
	expect_values(string::tformat("%s#ifdef missing\n1\n#elifdef m\n2\n#else\n3\n#end", source), 2);
	expect_values(string::tformat("%s#ifdef missing\n1\n#elifndef m\n2\n#else\n3\n#end", source), 3);
}

fn void ifdef_is_sequential() @test
{
	expect_values("#ifdef later\n1\n#else\n2\n#end\nconst later 1 end\n#ifdef later\n3\n#end", 2, 3);
}

fn void ifdef_does_not_expand_macros() @test
{
	expect_values("define boom nonsense end\n#ifdef boom\n1\n#end", 1);
}

fn void ifdef_follows_the_scope() @test
{
	String source = "define .int .64 end\nfn f int n -> as\nalloc any own 8 end\n#ifdef n\n1\n#end\n#ifdef own\n2\n#end\n#ifdef later\n9\n#end\n1 let int x in\n#ifdef x\n3\n#end\nend\n#ifdef x\n4\n#end\n_ end\n#ifdef n\n5\n#end\n#ifdef own\n6\n#end\n#ifdef x\n7\n#end";
	Program program = parse_text(source);
	long[] actual = values_of(&program);
	long[] expected = { 1, 2, 1, 3 };
	test::eq(actual.len, expected.len);
	foreach (i, value : expected) test::eq(actual[i], value);
}

fn void defines_are_names_for_ifdef() @test
{
	Program with_flag = parse_with("#ifdef FLAG\n1\n#else\n2\n#end\n#ifndef FLAG\n3\n#end", "linux-x64", "FLAG");
	test::eq(values_of(&with_flag).len, 1);
	test::eq(values_of(&with_flag)[0], 1);
	Program without_flag = parse_with("#ifdef FLAG\n1\n#else\n2\n#end\n#ifndef FLAG\n3\n#end");
	test::eq(values_of(&without_flag).len, 2);
	Program elif = parse_with("#ifdef A\n1\n#elifdef B\n2\n#end", "linux-x64", "B");
	test::eq(values_of(&elif)[0], 2);
}

fn void defines_do_not_create_symbols() @test
{
	Program program = parse_with("const FLAG 5 end define FLAG2 1 end FLAG", "linux-x64", "FLAG", "FLAG2");
	test::eq(values_of(&program)[0], 5);
	test::eq(program.constants.len(), 1);
}

fn void predefined_symbols_describe_every_target() @test
{
	foreach (target : TARGETS)
	{
		String source = string::tformat(
			"static_assert \"arch\" ARCH \"%s\" = end static_assert \"os\" OS \"%s\" = end static_assert \"target\" TARGET \"%s\" = end "
			"static_assert \"bits\" BITS %d = end static_assert \"libc\" LIBC %send static_assert \"cross\" CROSS %send",
			target.arch_name, target.os, target.name, target.bits, target.linux ? "! " : "", target.name == host_target_name() ? "! " : "");
		Program program = parse_text(source, target.name);
		test::eq(program.ops.len(), 0);
	}
}

fn void predefined_symbols_have_the_documented_values() @test
{
	String[] expected = {
		"linux-x64", "x64", "linux", "linux-x86", "x86", "linux", "linux-aarch64", "aarch64", "linux", "linux-riscv32", "riscv32", "linux",
		"mingw-x64", "x64", "windows", "windows-aarch64", "aarch64", "windows", "android-x86_64", "x64", "android", "elf-avr", "avr", "none",
		"elf-xtensa", "xtensa", "none", "mcu-x86", "x86", "none", "wasm32", "wasm32", "none", "wasm64", "wasm64", "none", "emscripten", "wasm32", "emscripten",
		"macos-x64", "x64", "macos", "ios-aarch64", "aarch64", "ios", "freebsd-x64", "x64", "freebsd", "netbsd-x86", "x86", "netbsd", "openbsd-x64", "x64", "openbsd",
	};
	for (sz i = 0; i < expected.len; i += 3)
	{
		Target* target = find_target(expected[i]);
		test::@check(target != null, "%s", expected[i]);
		test::eq(target.arch_name, expected[i + 1]);
		test::eq(target.os, expected[i + 2]);
	}
	test::eq(find_target("elf-avr").bits, 16);
}

fn void predefined_option_symbols() @test
{
	Options options = default_options();
	options.optimize = "-O2";
	options.entry = "start";
	options.debug = true;
	options.library = true;
	options.shared = true;
	Program program = parse_text(
		"static_assert \"o\" OPTIMIZE \"O2\" = end static_assert \"e\" ENTRY \"start\" = end static_assert \"d\" DEBUG end "
		"static_assert \"l\" LIBRARY SHARED & end static_assert \"v\" VERSION_MAJOR 0 = VERSION_MINOR 1 = & VERSION_PATCH 0 = & end", "linux-x64", &options);
	test::eq(program.ops.len(), 0);
	foreach (String flag : { "-O0", "-O1", "-O3", "-O4", "-O5", "-Os", "-Oz" })
	{
		Options other = default_options();
		other.optimize = flag;
		parse_text(string::tformat("static_assert \"o\" OPTIMIZE \"%s\" = end", flag[1..]), "linux-x64", &other);
	}
	Program plain = parse_text("static_assert \"d\" DEBUG ! end static_assert \"l\" LIBRARY ! end static_assert \"s\" SHARED ! end");
	test::eq(plain.ops.len(), 0);
}

fn void predefined_symbols_work_in_code() @test
{
	Program program = parse_text("ARCH BITS TARGET LIBRARY");
	test::eq(program.ops.len(), 4);
	test::eq(program.ops[0].kind, OpKind.PUSH_STR);
	test::eq(program.ops[0].text, "x64");
	test::eq(program.ops[1].operand, 64);
	test::eq(program.ops[2].text, "linux-x64");
	test::eq(program.ops[3].type, BOOL);
	test::eq(program.ops[3].operand, 0);
}

fn void predefined_symbols_can_be_shadowed() @test
{
	Program program = parse_text("const ARCH 5 end define BITS 7 end ARCH BITS fn f as 1 let int OS in OS end _ end");
	test::eq(values_of(&program)[0], 5);
	test::eq(values_of(&program)[1], 7);
	Program defined = parse_text("define TARGET 3 end static_assert \"t\" TARGET 3 = end");
	test::eq(defined.ops.len(), 0);
}

fn void string_constants() @test
{
	Program program = parse_text("const NAME \"abc\" end static_assert \"same\" NAME \"abc\" = end static_assert \"other\" NAME \"abd\" != end NAME");
	test::eq(program.constants.len(), 0);
	test::eq(program.ops.len(), 1);
	test::eq(program.ops[0].kind, OpKind.PUSH_STR);
	test::eq(program.ops[0].text, "abc");
	Program derived = parse_text("const A \"x\" end const B A end static_assert \"copy\" B \"x\" = end");
	test::eq(derived.ops.len(), 0);
}

fn void strings_support_stack_operations() @test
{
	Program program = parse_text("static_assert \"dup\" \"a\" dup = end static_assert \"swap\" \"x\" \"y\" <> _ \"y\" = end static_assert \"over\" \"a\" \"b\" <+> _ _ \"a\" = end");
	test::eq(program.ops.len(), 0);
}

fn void istype_is_evaluated_for_known_types() @test
{
	Program program = parse_text("define .int .64 end const C 1 end const T true end alloc any m 4 end struct P int x end alias int as I define .P .int end\n"
		"static_assert \"c\" istype C int end static_assert \"t\" istype T bool end static_assert \"m\" istype m ptr end static_assert \"i\" istype C I end\n"
		"#if istype C int\n1\n#end\n#if istype C ptr\n2\n#end\n#if istype m ptr istype C int &\n3\n#end\n"
		"fn f P p int n -> as\n#if istype p P\n4\n#end\n#if istype n bool\n5\n#end\n1 let bool b in\n#if istype b bool\n6\n#end\nend _ end");
	long[] actual = values_of(&program);
	long[] expected = { 1, 3, 4, 1, 6 };
	test::eq(actual.len, expected.len);
	foreach (i, value : expected) test::eq(actual[i], value);
}

fn void multiple_includes_follow_pragmas() @test
{
	Program once = parse_text("addin \"pp_once\" addin \"pp_once\" addin \"./test/programs/lib/pp_once\" addin \"./test/programs/lib/../lib/pp_once\"");
	test::eq(values_of(&once).len, 1);
	Program many = parse_text("addin \"pp_multiple\" addin \"pp_multiple\" addin \"pp_multiple\"");
	test::eq(values_of(&many).len, 3);
	Program mixed = parse_text("addin \"pp_once\" addin \"pp_multiple\" addin \"pp_once\" addin \"pp_multiple\"");
	test::eq(values_of(&mixed).len, 3);
}

fn void the_expansion_limit_pragma_ends_with_its_file() @test
{
	Program program = parse_text("addin \"pp_limit\" define a 1 end define b a end define c b end define d c end define e d end e");
	test::eq(values_of(&program).len, 1);
}

fn void pragmas_attach_to_the_next_function() @test
{
	Program program = parse_text(
		"#pragma inline\n#pragma export \"first_symbol\"\n#pragma internal\nfn first as end\n"
		"#pragma noinline\nfn second as end\nfn third as end\n"
		"#pragma export \"puts\"\nextern raw int n -> end");
	Function* first = program.find("first");
	test::eq(first.inline_mode, InlineMode.ALWAYS);
	test::eq(first.export_name, "first_symbol");
	test::@check(first.internal, "internal");
	test::eq(program.find("second").inline_mode, InlineMode.NEVER);
	test::@check(!program.find("second").internal, "second is public");
	test::eq(program.find("third").inline_mode, InlineMode.AUTOMATIC);
	test::eq(program.find("third").export_name, "");
	test::eq(program.find("raw").export_name, "puts");
}

fn void link_arguments_are_collected() @test
{
	Program program = parse_text("#pragma link_arg \"-lm\"\n#pragma link_arg \"libx.a\"\nfn main -> int as 0 end");
	test::eq(program.link_args.len(), 2);
	test::eq(program.link_args[0], "-lm");
	test::eq(program.link_args[1], "libx.a");
}

fn void the_entry_pragma_chooses_the_entry_function() @test
{
	Program program = parse_text("#pragma entry run\nfn run -> int as 0 end static_assert \"e\" ENTRY \"run\" = end");
	test::eq(program.entry, "run");
	Options options = default_options();
	options.entry = "start";
	options.entry_set = true;
	Program explicit = parse_text("#pragma entry run\nfn start -> int as 0 end static_assert \"e\" ENTRY \"start\" = end", "linux-x64", &options);
	test::eq(explicit.entry, "start");
}

fn void deprecated_applies_to_the_next_declaration_only() @test
{
	Program program = parse_text("#pragma deprecated \"old\"\ndefine a 1 end\ndefine b 2 end b");
	test::eq(values_of(&program).len, 1);
}

fn void the_expansion_limit_is_restored_between_files() @test
{
	Program program = parse_text("addin \"pp_limit\" define a 1 end define b a end define c b end define d c end d");
	test::eq(values_of(&program).len, 1);
}

fn void pragmas_in_skipped_branches_are_ignored() @test
{
	Program program = parse_text("#if false\n#pragma entry nowhere\n#pragma link_arg \"x\"\n#end\nfn main -> int as 0 end");
	test::eq(program.entry, "main");
	test::eq(program.link_args.len(), 0);
}

fn void directives_see_constants_defined_by_expressions() @test
{
	expect_values("const A 2 3 + end\n#if A 5 =\n1\n#end\nconst B A end\n#if B 5 =\n2\n#end", 1, 2);
}

fn void conditions_can_come_from_other_files() @test
{
	Program program = parse_text("addin \"sys\"\n#if BITS 64 =\n.int\n#end");
	test::@check(program.ops.len() > 0, "sys defines the word sizes");
}

fn void io_names_are_not_directives() @test
{
	foreach (String word : { "#c", "#v", "#", "#iffy", "#ifdefx", "# if", "#End", "#pragmas" }) test::@check(!is_directive(word), "%s", word);
	foreach (String word : DIRECTIVES) test::@check(is_directive(word), "%s", word);
}
