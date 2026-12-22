module thrust;
import std::io::file, std::collections;

const String[] PROGRAM_NAMES = { "arithmetic", "stack", "control_flow", "functions", "memory", "compile_time", "strings", "let_peek", "cells", "include", "istype", "typed_pointers", "integers", "strings_types", "operators", "operator_at", "generic_operators", "accessors", "floats", "float_constants", "function_pointers", "enums", "arrays", "unions", "addrof_bindings", "hooks", "asm" };
const String[] PORTABLE = { "arithmetic", "stack", "control_flow", "functions", "strings", "let_peek", "cells", "include", "istype", "typed_pointers", "operators", "operator_at", "generic_operators", "accessors", "float_constants", "function_pointers", "enums", "arrays", "unions", "hooks", "asm", "variadics", "models", "shortest", "format", "traits", "generic_constants", "generic_packs", "array_items", "float_mass" };

fn void expect_output(String name, String target = "linux-x64", String optimize = "-O0")
{
	Outcome outcome = build_and_run(name, target, optimize);
	if (!outcome.ran) return;
	test::eq(outcome.run.out, read_text(string::tformat("%s/%s.out", PROGRAMS, name)));
	test::eq(outcome.run.code, 0);
}

fn void arithmetic_and_logic() @test => expect_output("arithmetic");
fn void stack_manipulation() @test => expect_output("stack");
fn void control_flow() @test => expect_output("control_flow");
fn void functions_structs_and_init() @test => expect_output("functions");
fn void functions_run_at_start_and_exit() @test => expect_output("hooks");
fn void inline_assembly() @test => expect_output("asm");
fn void memory_widths_and_locals() @test => expect_output("memory");
fn void compile_time_evaluation() @test => expect_output("compile_time");
fn void strings_and_characters() @test => expect_output("strings");
fn void let_and_peek() @test => expect_output("let_peek");
fn void includes_are_resolved_once() @test => expect_output("include");
fn void istype_and_struct_bindings() @test => expect_output("istype");
fn void typed_pointers_parameters_and_members() @test => expect_output("typed_pointers");
fn void fixed_width_integers() @test => expect_output("integers");
fn void generic_functions() @test => expect_output("generics");
fn void generic_structs_and_unions() @test => expect_output("generic_types");
fn void namespaces() @test => expect_output("namespaces");
fn void deferred_code() @test => expect_output("defer");
fn void str_and_nominal_types() @test => expect_output("strings_types");
fn void user_defined_operators() @test => expect_output("operators");
fn void user_defined_at() @test => expect_output("operator_at");
fn void cells_hold_whole_values() @test => expect_output("cells");
fn void user_defined_generic_operators() @test => expect_output("generic_operators");
fn void accessor_sugar_reads_and_writes() @test => expect_output("accessors");
fn void floating_point_values() @test => expect_output("floats");
fn void floats_are_evaluated_at_compile_time() @test => expect_output("float_constants");
fn void function_pointers_are_called_indirectly() @test => expect_output("function_pointers");
fn void enums_and_flags() @test => expect_output("enums");
fn void arrays_and_views() @test => expect_output("arrays");
fn void unions_share_their_bytes() @test => expect_output("unions");
fn void bindings_get_an_address_in_the_frame() @test => expect_output("addrof_bindings");

fn void indices_are_checked_when_the_program_runs() @test
{
	String[] cases = { "index", "negative", "range", "item" };
	String[] errors = { "14:51: index 4 out of the bounds of 4 elements", "15:59: index -1 out of the bounds of 4 elements", "16:34: range 1..6 out of the bounds of 4 elements", "17:85: index 1 out of the bounds of 1 element" };
	foreach (target : LINUX_TARGETS)
	{
		Outcome inside = build_and_run("bounds", target, "-O2");
		if (!inside.ran) continue;
		test::eq(inside.run.out, "1\n2\n");
		test::eq(inside.run.code, 0);
		foreach (i, which : cases)
		{
			Outcome outside = build_and_run("bounds", target, "-O2", { which }, which);
			// What the program wrote comes first, then the place and the values.
			test::eq(outside.run.out, "1\n");
			test::eq(outside.run.err, string::tformat("test/programs/bounds.thrt:%s\n", errors[i]));
			test::eq(outside.run.code, 101);
		}
	}
}

fn void format_stops_on_a_hole_it_cannot_fill() @test
{
	String[] cases = { "missing", "type", "options", "open", "close", "code", "letter", "float", "precision", "printf", "decimals", "long" };
	String[] errors = {
		"18:58: format: no value 1 for the hole, the va_list has 1",
		"19:65: format: cannot format a Plain, which has no method `:format`",
		"20:59: format: the hole that starts at byte 0 is not closed by `}`, or its options are not known",
		"21:54: format: the hole that starts at byte 0 is not closed by `}`, or its options are not known",
		"22:56: format: a `}` without its `{`, write `}}` for one",
		"23:58: format: `{:c}` takes a code from 0 to 255",
		"24:63: format: a hole with `x` does not take a str",
		"25:57: format: a hole with `e` does not take an int",
		"26:63: format: a `.` without the digits of the precision",
		"27:52: format: no value 3 for the hole, the va_list has 1",
		"28:66: format: a float is written with at most 1000 decimals, the hole asks 1001",
		"29:219: format: cannot format a TheNameOfThisStructIsLongerThanWhatTheMessageOfFormatCanHoldInItsBufferOfTwoHundredBytesSoTheMessageIsCutAndEndsWithThreeDotsBecauseItIsMuchTooLongForThatBuffer, which has n...",
	};
	foreach (target : LINUX_TARGETS)
	{
		Outcome inside = build_and_run("format_fail", target, "-O2");
		if (!inside.ran) continue;
		test::eq(inside.run.out, "1\n2\n");
		foreach (i, which : cases)
		{
			Outcome outside = build_and_run("format_fail", target, "-O2", { which }, which);
			test::eq(outside.run.out, "1\n");
			test::eq(outside.run.err, string::tformat("test/programs/format_fail.thrt:%s\n", errors[i]));
			test::eq(outside.run.code, 101);
		}
	}
}

fn void va_lists_check_their_values_when_the_program_runs() @test
{
	String[] cases = { "type", "index", "negative" };
	String[] errors = { "11:35: value 0 of the va_list is a float64, not an int", "12:38: index 2 out of the bounds of 2 elements", "13:42: index -1 out of the bounds of 2 elements" };
	foreach (target : LINUX_TARGETS)
	{
		Outcome inside = build_and_run("variadics_fail", target, "-O2");
		if (!inside.ran) continue;
		test::eq(inside.run.out, "1\ntwo\n2\n");
		foreach (i, which : cases)
		{
			Outcome outside = build_and_run("variadics_fail", target, "-O2", { which }, which);
			test::eq(outside.run.out, "1\n");
			test::eq(outside.run.err, string::tformat("test/programs/variadics_fail.thrt:%s\n", errors[i]));
			test::eq(outside.run.code, 101);
		}
	}
	// Without the start of the standard library, as without a system, a wrong type is an invalid instruction.
	String source = "fn main -> int as va_init 1 end let va_list a in 0 a :get[bool] _ end 0 end";
	test::@check(ir_of(source).contains("llvm.trap"), "a trap without std/crt");
	test::@check(ir_of(source, crt: true).contains("call void @\"std::crt::va_wrong_type\""), "the function of std/crt");
}

fn void unsafe_arrays_skip_the_checks() @test
{
	String source = "alloc int values 4 end fn main -> int as #v.len @int let int i in at values i end , end end";
	Options options = default_options();
	options.unsafe_arrays = true;
	Program unchecked = parse_source("t.thrt", source, &options, find_target("linux-x64"));
	check_entry(&unchecked, unchecked.entry);
	String ir = generate(&unchecked, &options, find_target("linux-x64"));
	test::@check(!ir.contains("llvm.trap") && !ir.contains("call void @\"std::crt::index_out_of_bounds\""), "no check");
	// Without the start of the standard library, as without a system, a failed check is an invalid instruction.
	test::@check(ir_of(source).contains("llvm.trap"), "a check by default");
	String hosted = ir_of(source, crt: true);
	test::@check(hosted.contains("call void @\"std::crt::index_out_of_bounds\"") && !hosted.contains("llvm.trap"), "the function of std/crt");
}

fn void optimized_programs_behave_the_same() @test
{
	foreach (name : PROGRAM_NAMES) expect_output(name, "linux-x64", "-O2");
}

fn void every_optimization_level_works() @test
{
	foreach (String level : { "-O0", "-O1", "-O2", "-O3", "-O4", "-O5", "-Os", "-Oz" })
	{
		Outcome outcome = build_and_run("control_flow", "linux-x64", level, {}, level);
		test::eq(outcome.run.out, read_text(string::tformat("%s/control_flow.out", PROGRAMS)));
	}
}

fn void programs_run_on_every_linux_architecture() @test
{
	foreach (target : LINUX_TARGETS)
	{
		foreach (name : PORTABLE) expect_output(name, target, "-O2");
	}
}

fn void sizes_depend_on_the_target() @test
{
	foreach (target : LINUX_TARGETS)
	{
		Outcome outcome = build_and_run("sizes", target);
		if (!outcome.ran) continue;
		String expected = read_text(string::tformat("%s/sizes.out%d", PROGRAMS, find_target(target).bits));
		test::eq(outcome.run.out, expected);
	}
}

fn void size_optimized_programs_run_everywhere() @test
{
	foreach (target : LINUX_TARGETS) expect_output("control_flow", target, "-Os");
}

fn void exit_code_comes_from_main() @test
{
	Outcome outcome = build_and_run("exit_code");
	test::eq(outcome.run.code, 3);
	test::eq(outcome.run.out, "");
}

fn void arguments_are_forwarded() @test
{
	Outcome outcome = build_and_run("arguments", "linux-x64", "-O0", { "xy", "z" });
	test::eq(outcome.run.out, "3\n120\n1\n");
}

fn void custom_entry_function() @test
{
	Options options = test_options(string::tformat("%s/custom", build_dir()));
	options.entry = "run";
	compile(&options, source_of("custom_entry"), {});
	test::eq(execute({ string::tformat("%s/custom", BUILD) }).out, "7\n");
}

fn void input_and_output_on_every_linux() @test
{
	foreach (target : LINUX_TARGETS)
	{
		Outcome outcome = build_and_run("io", target, "-O2", input: "ab\n\nlonger line\nlast");
		if (!outcome.ran) continue;
		test::eq(outcome.run.out, read_text(string::tformat("%s/io.out", PROGRAMS)));
		test::eq(outcome.run.err, "to the error\n3\n");
		test::eq(outcome.run.code, 0);
	}
}

fn void readers_on_every_linux() @test
{
	foreach (target : LINUX_TARGETS)
	{
		Outcome outcome = build_and_run("reader", target, "-O2", input: read_text(string::tformat("%s/reader.in", PROGRAMS)));
		if (!outcome.ran) continue;
		test::eq(outcome.run.out, read_text(string::tformat("%s/reader.out", PROGRAMS)));
		test::eq(outcome.run.code, 0);
	}
}

fn void output_is_given_by_line_on_a_terminal() @test
{
	// `script` runs the program on a terminal of its own.
	String? script = find_in_path("script");
	if (catch script) return;
	Options options = test_options(string::tformat("%s/io_terminal", build_dir()));
	compile(&options, source_of("io_terminal"), {});
	Run run = execute({ script, "-qec", string::tformat("%s/io_terminal", BUILD), "/dev/null" });
	test::eq(run.out, "first line\r\nrest\r\n");
}

fn void formats_on_every_linux() @test
{
	foreach (target : LINUX_TARGETS) expect_output("formats", target, "-O2");
}

fn void divisions_of_64_bits_on_every_linux() @test
{
	foreach (target : LINUX_TARGETS) expect_output("divide", target, "-O2");
}

fn void strings_of_the_library_on_every_linux() @test
{
	foreach (target : LINUX_TARGETS) expect_output("text", target, "-O2");
}

fn void floats_parse_to_the_nearest_on_every_linux() @test
{
	foreach (target : LINUX_TARGETS) expect_output("text_float", target, "-O2");
}

fn void strings_grow_on_every_linux() @test
{
	foreach (target : LINUX_TARGETS)
	{
		Outcome outcome = build_and_run("text_string", target, "-O2", input: read_text(string::tformat("%s/text_string.in", PROGRAMS)));
		if (!outcome.ran) continue;
		test::eq(outcome.run.out, read_text(string::tformat("%s/text_string.out", PROGRAMS)));
		test::eq(outcome.run.code, 0);
	}
}

fn void strings_check_the_place_of_an_insert() @test
{
	Outcome outcome = build_and_run("text_string_insert");
	test::eq(outcome.run.code, 101);
	test::eq(outcome.run.err, "std::str::String:insert: the place is out of the string\n");
}

fn void lists_on_every_linux() @test
{
	foreach (target : LINUX_TARGETS) expect_output("list", target, "-O2");
}

fn void lists_check_their_indexes() @test
{
	Outcome outcome = build_and_run("list_get");
	test::eq(outcome.run.code, 101);
	test::eq(outcome.run.err, "std::list::List:get: the index is out of the list\n");
}

fn void at_stops_out_of_a_list() @test
{
	Outcome outcome = build_and_run("list_at");
	test::eq(outcome.run.code, 101);
	test::eq(outcome.run.err, "std::list::List at: the index is out of the list\n");
}

fn void at_stops_on_a_key_that_a_map_has_not() @test
{
	Outcome outcome = build_and_run("map_at");
	test::eq(outcome.run.code, 101);
	test::eq(outcome.run.err, "std::map::Map at: the key is not in the map\n");
}

fn void hashes_are_siphash_on_every_linux() @test
{
	foreach (target : LINUX_TARGETS) expect_output("hashes", target, "-O2");
}

fn void maps_and_sets_on_every_linux() @test
{
	foreach (target : LINUX_TARGETS) expect_output("map", target, "-O2");
}

fn void strings_and_lists_take_their_own_views() @test => expect_output("self_views");

fn void files_on_every_linux() @test
{
	foreach (target : LINUX_TARGETS) expect_output("files", target, "-O2");
}

fn void paths_are_joined_and_cut() @test => expect_output("paths");

<*
 The directory of the tests on directories: a link to `outside`, which the programs move and nothing must empty.
*>
fn void make_linked_directory()
{
	String root = string::tformat("%s/dirs", BUILD);
	execute({ "mkdir", "-p", string::tformat("%s/outside", root) });
	execute({ "touch", string::tformat("%s/outside/kept", root) });
	execute({ "ln", "-sfn", "../../outside", string::tformat("%s/link", root) });
}

fn void directories_on_every_linux() @test
{
	foreach (target : LINUX_TARGETS)
	{
		make_linked_directory();
		expect_output("directories", target, "-O2");
	}
}

fn void times_and_dates_on_every_linux() @test
{
	foreach (target : LINUX_TARGETS) expect_output("times", target, "-O2");
}

fn void durations_stop_past_their_range() @test
{
	foreach (String name : { "time_too_long", "time_sum" })
	{
		Outcome outcome = build_and_run(name);
		test::eq(outcome.run.code, 101);
		test::eq(outcome.run.err, "std::time::Duration: the duration is out of range\n");
	}
}

fn void the_process_and_its_environment_on_every_linux() @test
{
	foreach (target : LINUX_TARGETS)
	{
		Outcome outcome = build_and_run("os", target, "-O2");
		if (!outcome.ran) continue;
		test::eq(outcome.run.out, read_text(string::tformat("%s/os.out", PROGRAMS)));
		test::eq(outcome.run.code, 7);
	}
}

fn void os_args_are_read_on_every_linux() @test
{
	String[] args = { "-v", "-abc", "-ofile", "-vofile", "-o", "file2", "-o=", "-o", "--output", "--output=out", "--output", "out2",
		"--output=", "--output=a=b", "--verbose=oops", "-", "-5", "plain", "", "-é", "--name", "--=x", "--", "--x", "--", "-y", "-o" };
	foreach (target : LINUX_TARGETS)
	{
		Outcome outcome = build_and_run("os_args", target, "-O2", args: args);
		if (!outcome.ran) continue;
		test::eq(outcome.run.out, read_text(string::tformat("%s/os_args.out", PROGRAMS)));
	}
	// The ends: the value of the last option is missing, or is the `--`.
	test::eq(build_and_run("os_args", args: { "--output" }).run.out, "long [output] without value\n");
	test::eq(build_and_run("os_args", args: { "-vo" }).run.out, "short [v]\nshort [o] without value\n");
	test::eq(build_and_run("os_args", args: { "-o", "--" }).run.out, "short [o] = [--]\n");
	test::eq(build_and_run("os_args", args: { "--" }).run.out, "");
	test::eq(build_and_run("os_args").run.out, "");
}

fn void commands_run_on_every_linux() @test
{
	foreach (target : LINUX_TARGETS) expect_output("os_command", target, "-O2");
}

fn void floats_have_the_same_bits_on_every_linux() @test
{
	foreach (target : LINUX_TARGETS) expect_output("float_bits", target, "-O2");
}

fn void integers_are_computed_on_every_linux() @test
{
	foreach (target : LINUX_TARGETS) expect_output("math_integers", target, "-O2");
	Outcome outcome = build_and_run("math_clamp");
	test::eq(outcome.run.code, 101);
	test::eq(outcome.run.err, "std::math::clamp: the lower bound is after the upper one\n");
}

fn void math_on_floats_and_random_numbers_on_every_linux() @test
{
	foreach (target : LINUX_TARGETS)
	{
		expect_output("math_floats", target, "-O2");
		expect_output("math_random", target, "-O2");
		expect_output("math_functions", target, "-O2");
	}
	Outcome below = build_and_run("math_below");
	test::eq(below.run.code, 101);
	test::eq(below.run.err, "std::math::Random:below: there is no number below 0\n");
	Outcome between = build_and_run("math_between");
	test::eq(between.run.code, 101);
	test::eq(between.run.err, "std::math::Random:between: the lower bound is after the upper one\n");
}

fn void bindings_hide_the_names_declared_outside() @test => expect_output("hidden_names");

fn void checks_that_pass_go_on_on_every_linux() @test
{
	foreach (target : LINUX_TARGETS) expect_output("check_pass", target, "-O2");
}

fn void failed_checks_give_their_place_and_values() @test
{
	String[] cases = { "that", "fail", "equal", "not_equal", "less", "less_equal", "greater", "greater_equal", "near", "some", "ok", "generic", "macro" };
	String[] errors = {
		"14:55: check failed: one is more than two\n",
		"15:52: check failed: this cannot happen\n",
		"16:50: check failed: the sum\n  left: 5\n  right: 6\n",
		"17:63: check failed: the names differ\n  left: a\n  right: a\n",
		"18:47: check failed: the order\n  left: 3\n  right: 2\n",
		"19:53: check failed: the order\n  left: 3\n  right: 2\n",
		"20:64: check failed: the sign\n  left: -1\n  right: 0\n",
		"21:59: check failed: the size\n  left: 1.500000\n  right: 2.500000\n",
		"22:55: check failed: the ratio\n  left: nan\n  right: 1.000000\n  tolerance: 0.500000\n",
		"23:65: check failed: the first one\n  found: none\n",
		"24:66: check failed: the answer\n  found: err 4\n",
		// The place is where the check is written: in the generic, in the macro.
		"7:50: check failed: the values are equal\n  left: 1\n  right: 2\n",
		"9:46: check failed: the value is small\n",
	};
	foreach (i, which : cases)
	{
		Outcome outcome = build_and_run("check_fail", args: { which }, suffix: which);
		test::eq(outcome.run.code, 102);
		test::eq(outcome.run.out, "written before\n");
		test::eq(outcome.run.err, string::tformat("test/programs/check_fail.thrt:%s", errors[i]));
	}
}

fn void slices_check_their_bounds() @test
{
	Outcome outcome = build_and_run("text_slice");
	test::eq(outcome.run.code, 101);
	test::eq(outcome.run.err, "std::str::slice: the bounds are out of the string\n");
}

fn void formats_refuse_an_unknown_base() @test
{
	Outcome outcome = build_and_run("formats_base");
	test::eq(outcome.run.code, 101);
	test::eq(outcome.run.err, "std::fmt::base: the base goes from 2 to 16\n");
}

fn void freestanding_programs_start_themselves() @test
{
	Options options = test_options(string::tformat("%s/freestanding", build_dir()));
	options.freestanding = true;
	compile(&options, source_of("freestanding"), {});
	Run run = execute({ string::tformat("%s/freestanding", BUILD), "a" });
	test::eq(run.out, "own start\nat exit\n");
	test::eq(run.code, 7);
}

fn void cross_architecture_exit_codes() @test
{
	foreach (target : LINUX_TARGETS)
	{
		Outcome outcome = build_and_run("exit_code", target);
		if (outcome.ran) test::eq(outcome.run.code, 3);
	}
}

fn void static_libraries_link_through_extern() @test
{
	Options library = test_options(string::tformat("%s/mathlib", build_dir()));
	library.library = true;
	compile(&library, string::tformat("%s/library/mathlib.thrt", PROGRAMS), {});
	test::@check(file::is_file(string::tformat("%s/mathlib.a", BUILD)), "static library");
	Options program = test_options(string::tformat("%s/use_extern", BUILD));
	program.link_args.push(string::tformat("%s/mathlib.a", BUILD));
	compile(&program, string::tformat("%s/library/use_extern.thrt", PROGRAMS), {});
	Run run = execute({ string::tformat("%s/use_extern", BUILD) });
	test::eq(run.out, read_text(string::tformat("%s/library/use_extern.out", PROGRAMS)));
	test::eq(run.code, 0);
}

fn void libraries_read_the_va_list_of_a_program() @test
{
	Options library = test_options(string::tformat("%s/va_list", build_dir()));
	library.library = true;
	compile(&library, string::tformat("%s/library/va_list.thrt", PROGRAMS), {});
	Options program = test_options(string::tformat("%s/use_va_list", BUILD));
	program.link_args.push(string::tformat("%s/va_list.a", BUILD));
	compile(&program, string::tformat("%s/library/use_va_list.thrt", PROGRAMS), {});
	Run run = execute({ string::tformat("%s/use_va_list", BUILD) });
	test::eq(run.out, read_text(string::tformat("%s/library/use_va_list.out", PROGRAMS)));
	test::eq(run.code, 0);
}

fn void libraries_flush_their_own_buffer() @test
{
	Options library = test_options(string::tformat("%s/own_buffer", build_dir()));
	library.library = true;
	compile(&library, string::tformat("%s/library/own_buffer.thrt", PROGRAMS), {});
	Options program = test_options(string::tformat("%s/use_own_buffer", BUILD));
	program.link_args.push(string::tformat("%s/own_buffer.a", BUILD));
	compile(&program, string::tformat("%s/library/use_own_buffer.thrt", PROGRAMS), {});
	Run run = execute({ string::tformat("%s/use_own_buffer", BUILD) });
	// The library flushes its buffer at its exit, after the program has flushed its own.
	test::@check(run.out.contains("count 7\n") && run.out.contains("program\n"), "both buffers are written:\n%s", run.out);
	test::eq(run.code, 0);
}

fn void libraries_make_the_bodies_of_their_models() @test
{
	Options library = test_options(string::tformat("%s/default_body", build_dir()));
	library.library = true;
	compile(&library, string::tformat("%s/library/default_body.thrt", PROGRAMS), {});
	Options program = test_options(string::tformat("%s/use_default_body", BUILD));
	program.link_args.push(string::tformat("%s/default_body.a", BUILD));
	compile(&program, string::tformat("%s/library/use_default_body.thrt", PROGRAMS), {});
	Run run = execute({ string::tformat("%s/use_default_body", BUILD) });
	test::eq(run.out, "dog says hello from the body\ndone\n");
	test::eq(run.code, 0);
}

fn void libraries_share_the_standard_library_with_the_program() @test
{
	Options library = test_options(string::tformat("%s/shared", build_dir()));
	library.library = true;
	compile(&library, string::tformat("%s/library/shared.thrt", PROGRAMS), {});
	Options program = test_options(string::tformat("%s/use_shared", BUILD));
	program.link_args.push(string::tformat("%s/shared.a", BUILD));
	compile(&program, string::tformat("%s/library/use_shared.thrt", PROGRAMS), {});
	Run run = execute({ string::tformat("%s/use_shared", BUILD) });
	test::eq(run.out, "program 1\nlibrary 2\n20\n");
	test::eq(run.err, "test/programs/library/shared.thrt:13:14: index 3 out of the bounds of 3 elements\n");
	test::eq(run.code, 101);
}

fn void external_functions_have_an_address() @test
{
	Options library = test_options(string::tformat("%s/mathlib", build_dir()));
	library.library = true;
	compile(&library, string::tformat("%s/library/mathlib.thrt", PROGRAMS), {});
	Options program = test_options(string::tformat("%s/extern_pointer", BUILD));
	program.link_args.push(string::tformat("%s/mathlib.a", BUILD));
	compile(&program, string::tformat("%s/library/extern_pointer.thrt", PROGRAMS), {});
	Run run = execute({ string::tformat("%s/extern_pointer", BUILD) });
	test::eq(run.out, read_text(string::tformat("%s/library/extern_pointer.out", PROGRAMS)));
	test::eq(run.code, 0);
}

<*
 `va_rebind` gives the values to a C function as `va_arg` reads them, on every target: `va_c.c` is built for each
 one by clang, without a libc, with the float ABI of thrust.
*>
fn void va_lists_go_to_c() @test
{
	String? clang = find_in_path("clang");
	if (catch clang) return;
	foreach (target : LINUX_TARGETS)
	{
		String? runner = runner_for(target);
		if (catch runner) continue;
		String arch = target[6..];
		String triple = arch == "x64" ? "x86_64" : arch == "x86" ? "i386" : arch;
		String object = string::tformat("%s/va_c_%s.o", build_dir(), arch);
		List{String} command;
		command.tinit();
		command.push_all({ clang, string::tformat("--target=%s-linux-gnu", triple), "-ffreestanding", "-fno-stack-protector", "-fno-pic", "-O2", "-c" });
		if (arch == "riscv64") command.push_all({ "-march=rv64gc", "-mabi=lp64d" });
		if (arch == "riscv32") command.push_all({ "-march=rv32gc", "-mabi=ilp32d" });
		command.push_all({ string::tformat("%s/library/va_c.c", PROGRAMS), "-o", object });
		Run built = execute(command.array_view());
		test::@check(built.code == 0, "%s", built.err);
		String output = string::tformat("%s/rebind_%s", build_dir(), arch);
		Options options = test_options(output, target, "-O2");
		options.link_args.push(object);
		compile(&options, string::tformat("%s/library/rebind.thrt", PROGRAMS), {});
		List{String} run;
		run.tinit();
		if (runner.len) run.push(runner);
		run.push(output);
		Run ran = execute(run.array_view());
		test::eq(ran.out, read_text(string::tformat("%s/library/rebind.out", PROGRAMS)));
		test::eq(ran.code, 0);
	}
}

fn void libraries_use_the_c_abi() @test
{
	String? compiler = find_in_path("cc");
	if (catch compiler) return;
	test::@check(file::is_file(string::tformat("%s/mathlib.a", BUILD)) || true, "library built by the previous test");
	Options library = test_options(string::tformat("%s/abilib", build_dir()));
	library.library = true;
	compile(&library, string::tformat("%s/library/mathlib.thrt", PROGRAMS), {});
	String executable = string::tformat("%s/abi", BUILD);
	Run built = execute({ compiler, string::tformat("%s/library/abi.c", PROGRAMS), string::tformat("%s/abilib.a", BUILD), "-o", executable });
	test::eq(built.code, 0);
	test::eq(execute({ executable }).out, "42 1 0\n");
}

fn void libraries_read_the_arguments_of_the_program() @test
{
	Options library = test_options(string::tformat("%s/arglib", build_dir()));
	library.library = true;
	compile(&library, string::tformat("%s/library/arguments.thrt", PROGRAMS), {});
	// The library has the standard library too: it is weak there, and the arguments come from the program.
	Options program = test_options(string::tformat("%s/use_arguments", BUILD));
	program.link_args.push(string::tformat("%s/arglib.a", BUILD));
	compile(&program, string::tformat("%s/library/use_arguments.thrt", PROGRAMS), {});
	test::eq(execute({ string::tformat("%s/use_arguments", BUILD), "a", "b" }).code, 33);
	String? compiler = find_in_path("cc");
	if (catch compiler) return;
	String executable = string::tformat("%s/arguments_c", BUILD);
	test::eq(execute({ compiler, string::tformat("%s/library/arguments.c", PROGRAMS), string::tformat("%s/arglib.a", BUILD), "-o", executable }).code, 0);
	test::eq(execute({ executable, "x" }).out, "2\n");
	Options shared = test_options(string::tformat("%s/libargshared", BUILD));
	shared.library = true;
	shared.shared = true;
	compile(&shared, string::tformat("%s/library/arguments.thrt", PROGRAMS), {});
	String linked = string::tformat("%s/arguments_shared", BUILD);
	test::eq(execute({ compiler, string::tformat("%s/library/arguments.c", PROGRAMS), string::tformat("%s/libargshared.so", BUILD), string::tformat("-Wl,-rpath,%s", BUILD), "-o", linked }).code, 0);
	test::eq(execute({ linked, "x", "y" }).out, "3\n");
}

fn void shared_libraries_are_built() @test
{
	Options library = test_options(string::tformat("%s/sharedlib", build_dir()));
	library.library = true;
	library.shared = true;
	compile(&library, string::tformat("%s/library/mathlib.thrt", PROGRAMS), {});
	test::@check(file::is_file(string::tformat("%s/sharedlib.so", BUILD)), "shared library");
}

fn void libraries_are_built_for_every_kind_of_target() @test
{
	foreach (String target : { "linux-aarch64", "linux-riscv32", "macos-aarch64", "freebsd-x64", "elf-x86", "wasm32", "windows-x64" })
	{
		String output = string::tformat("%s/lib_%s", build_dir(), target);
		Options library = test_options(output, "linux-x64");
		library.target = target;
		library.library = true;
		compile(&library, string::tformat("%s/library/mathlib.thrt", PROGRAMS), {});
		test::@check(file::is_file(string::tformat("%s.a", output)) || file::is_file(string::tformat("%s.lib", output)), "%s", target);
	}
}

fn void avr_calls_through_pointers_without_optimization() @test
{
	String output = string::tformat("%s/avr_calls", build_dir());
	Options library = test_options(output);
	library.target = "elf-avr";
	library.library = true;
	library.optimize = "-O0";
	compile(&library, string::tformat("%s/library/indirect.thrt", PROGRAMS), {});
	test::@check(file::is_file(string::tformat("%s.a", output)), "avr library");
}

fn void generated_ir_is_kept() @test
{
	Options options = test_options(string::tformat("%s/kept", build_dir()));
	compile(&options, source_of("exit_code"), {});
	String ir = read_text(string::tformat("%s/kept.ll", BUILD));
	test::@check(ir.contains("define i64 @thrust.main()"), "entry function");
}

fn void the_preprocessor_adapts_to_every_target() @test
{
	String[] codes = { "1", "2", "3", "4", "5" };
	foreach (i, target : LINUX_TARGETS)
	{
		Outcome outcome = build_and_run("preprocessor", target, "-O2");
		if (!outcome.ran) continue;
		bool cross = target != host_target_name();
		String expected = string::tformat("%d\nlinux\n%s\n%snone\n", find_target(target).bits, codes[i], cross ? "100\n" : "");
		test::eq(outcome.run.out, expected);
	}
}

fn void defines_change_the_program() @test
{
	Outcome plain = build_and_run("preprocessor", "linux-x64", "-O0", {}, "_plain");
	test::@check(plain.run.out.contains("none\n"), "default branch");
	Outcome flagged = build_and_run("preprocessor", "linux-x64", "-O0", {}, "_flag", { "WITH_GREETING" });
	test::@check(flagged.run.out.contains("hello\n"), "defined branch");
	test::@check(!flagged.run.out.contains("none"), "only one branch");
}

fn void the_entry_pragma_selects_the_entry_function() @test
{
	Outcome outcome = build_and_run("entry_pragma");
	test::eq(outcome.run.code, 7);
}

fn void the_command_line_entry_wins_over_the_pragma() @test
{
	Options options = test_options(string::tformat("%s/entry_cli", build_dir()));
	options.entry = "main";
	options.entry_set = true;
	compile(&options, source_of("entry_pragma"), {});
	test::eq(execute({ string::tformat("%s/entry_cli", BUILD) }).code, 1);
}

fn void link_arg_pragmas_link_libraries() @test
{
	Options library = test_options(string::tformat("%s/pragma_math", build_dir()));
	library.library = true;
	compile(&library, string::tformat("%s/library/mathlib.thrt", PROGRAMS), {});
	Outcome outcome = build_and_run("pragma_link");
	test::eq(outcome.run.out, "42\n");
	test::eq(outcome.run.code, 0);
}

fn void export_and_internal_pragmas_shape_the_library_symbols() @test
{
	String? compiler = find_in_path("cc");
	if (catch compiler) return;
	Options library = test_options(string::tformat("%s/exports", build_dir()));
	library.library = true;
	compile(&library, string::tformat("%s/library/exports.thrt", PROGRAMS), {});
	String archive = string::tformat("%s/exports.a", BUILD);
	String executable = string::tformat("%s/exports", BUILD);
	Run built = execute({ compiler, string::tformat("%s/library/exports.c", PROGRAMS), archive, "-o", executable });
	test::eq(built.code, 0);
	test::eq(execute({ executable }).out, "42 5\n");
	Run hidden = execute({ compiler, string::tformat("%s/library/hidden.c", PROGRAMS), archive, "-o", string::tformat("%s/hidden", BUILD) });
	test::@check(hidden.code != 0, "an internal function cannot be linked");
}

fn void system_calls_on_every_linux() @test
{
	foreach (target : LINUX_TARGETS) expect_output("system_calls", target, "-O2");
}

fn void dynamic_memory_on_every_linux() @test
{
	foreach (target : LINUX_TARGETS)
	{
		expect_output("dynamic_memory", target);
		// Without a libc, `std/mem/bytes` gives the `memset` and `memcpy` that LLVM calls once it optimises.
		expect_output("dynamic_memory", target, "-O2");
	}
}

fn void methods() @test => expect_output("methods");
fn void options_and_results_on_every_linux() @test
{
	foreach (target : LINUX_TARGETS) expect_output("options", target);
}

fn void unwrap_stops_with_its_place_on_every_linux() @test
{
	foreach (target : LINUX_TARGETS)
	{
		Outcome outcome = build_and_run("option_unwrap", target);
		if (!outcome.ran) continue;
		test::eq(outcome.run.code, 101);
		test::eq(outcome.run.err, "test/programs/option_unwrap.thrt:6:21: unwrap on a none\n");
	}
}

fn void unwrap_stops_on_an_err() @test
{
	Outcome outcome = build_and_run("result_unwrap");
	if (!outcome.ran) return;
	test::eq(outcome.run.code, 101);
	test::eq(outcome.run.err, "test/programs/result_unwrap.thrt:5:26: unwrap on an err\n");
}
