module thrust;
import std::os, std::os::env, std::os::posix, std::io::file, std::io::path, std::collections;

const String COMMAND_VARIABLE = "THRUST_COMMAND";
const String DIRECTORY_VARIABLE = "THRUST_DIRECTORY";
const String PROJECTS = "test/projects";

<*
 The command line ends the process, so the test binary runs it again with the arguments of
 COMMAND_VARIABLE, one per line.
*>
fn void command_child() @init
{
	String? line = env::tget_var(COMMAND_VARIABLE);
	if (catch line) return;
	if (try directory = env::tget_var(DIRECTORY_VARIABLE)) posix::chdir(directory.zstr_tcopy());
	List{String} args;
	args.tinit();
	args.push("thrust");
	args.push_all(line.tsplit("\n"));
	os::exit(command_line(args.array_view()));
}

fn Run thrust(String[] args, String directory = "")
{
	DString line;
	line.tinit();
	foreach (i, arg : args) line.appendf(i ? "\n%s" : "%s", arg);
	// The environment is replaced: `c3c` is found through PATH.
	return execute({ SELF }, { string::tformat("%s=%s", COMMAND_VARIABLE, line.str_view()), string::tformat("PATH=%s", env::tget_var("PATH") ?? ""), string::tformat("%s=%s", DIRECTORY_VARIABLE, directory.len ? directory : ".") });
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

fn void projects_build_run_and_clean_their_targets() @test
{
	String root = string::tformat("%s/demo", PROJECTS);
	// From a directory of the project, which is found above it.
	Run built = thrust({ "build", "-s" }, string::tformat("%s/src", root));
	test::eq(built.code, 0);
	foreach (output : (String[3]){ "demo", "loud", "shapes.a" }) test::@check(file::is_file(string::tformat("%s/build/debug/%s", root, output)), "%s", output);
	Run several = thrust({ "run", "-s" }, root);
	test::eq(several.code, 1);
	test::@check(several.err.contains("several executables, name the one to run: `demo`, `other`"), "%s", several.err);
	test::eq(thrust({ "run", "-s", "other" }, root).out, "99\n");
	// The debug profile is not optimized; the release one has the level of the target.
	test::eq(thrust({ "run", "-s", "demo", "--", "a", "b" }, root).out, "20\n0\n");
	test::eq(thrust({ "run", "--release", "-s", "demo", "--", "a" }, root).out, "10\n1\n");
	test::@check(file::is_file(string::tformat("%s/build/release/demo", root)), "release");
	test::@check(thrust({ "run", "-s", "shapes" }, root).err.contains("is a static library, only an executable runs"), "library");
	test::@check(thrust({ "build", "-s", "nope" }, root).err.contains("no target `nope`; its targets are `demo`, `other`, `shapes`"), "unknown target");
	test::eq(thrust({ "clean", "-s" }, root).code, 0);
	test::@check(!file::is_dir(string::tformat("%s/build", root)), "clean");
}

fn void commands_of_projects_need_a_project() @test
{
	Run run = thrust({ "build" }, "/");
	test::eq(run.code, 1);
	test::@check(run.err.contains("no `project.thrt` in this directory or above it"), "%s", run.err);
}

<*
 The projects of `test/projects/errors`, each with the error of its `.err`, where `$ROOT` is its directory.
*>
fn void errors_of_project_files() @test
{
	String errors = string::tformat("%s/errors", PROJECTS);
	PathList entries = path::ls(tmem, path::tnew(errors)!!)!!;
	foreach (entry : entries)
	{
		String name = entry.basename();
		String directory = string::tformat("%s/%s", errors, name);
		if (!file::is_dir(directory)) continue;
		Run run = thrust({ "build", "-s" }, directory);
		test::eq(run.code, 1);
		String root = (String)path::tnew(directory)!!.absolute(tmem)!!;
		expect_err({ .err = run.err.treplace(root, "$ROOT") }, string::tformat("%s/%s.err", errors, name));
	}
}
