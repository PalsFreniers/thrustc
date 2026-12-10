module thrust;
import std::os, std::os::env, std::collections;

const String COMMAND_VARIABLE = "THRUST_COMMAND";

<*
 The command line ends the process, so the test binary runs it again with the arguments of
 COMMAND_VARIABLE, one per line.
*>
fn void command_child() @init
{
	String? line = env::tget_var(COMMAND_VARIABLE);
	if (catch line) return;
	List{String} args;
	args.tinit();
	args.push("thrust");
	args.push_all(line.tsplit("\n"));
	os::exit(command_line(args.array_view()));
}

fn Run thrust(String[] args)
{
	DString line;
	line.tinit();
	foreach (i, arg : args) line.appendf(i ? "\n%s" : "%s", arg);
	// The environment is replaced: `c3c` is found through PATH.
	return execute({ SELF }, { string::tformat("%s=%s", COMMAND_VARIABLE, line.str_view()), string::tformat("PATH=%s", env::tget_var("PATH") ?? "") });
}

fn void run_compiles_and_runs_with_the_arguments() @test
{
	standard_library();
	String output = string::tformat("%s/cli_run", build_dir());
	Run run = thrust({ "-I", "test/programs/lib", "run", "-s", "-o", output, "test/programs/arguments.thrt", "one", "two" });
	test::eq(run.code, 0);
	test::eq(thrust({ "-I", "test/programs/lib", "-c", "-s", "-r", "-o", output, "test/programs/arguments.thrt", "one", "two" }).out, run.out);
	Run compiled = thrust({ "-I", "test/programs/lib", "compile", "-s", "-o", output, "test/programs/arguments.thrt" });
	test::eq(compiled.code, 0);
	test::eq(compiled.out, "");
}

fn void unknown_commands_are_refused() @test
{
	Run run = thrust({ "build2" });
	test::eq(run.code, 1);
	test::@check(run.err.contains("unknown command `build2`"), "%s", run.err);
}
