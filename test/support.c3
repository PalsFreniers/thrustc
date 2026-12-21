module thrust;
import std::io, std::io::file, std::io::path, std::os, std::os::env, std::os::process, std::os::posix, std::collections, libc;

const String PROGRAMS = "test/programs";
const String BUILD = "build/test";
const String[] LINUX_TARGETS = { "linux-x64", "linux-x86", "linux-aarch64", "linux-riscv64", "linux-riscv32" };

fn Options default_options(String target = "linux-x64")
{
	Options options = { .expansion_limit = DEFAULT_EXPANSION_LIMIT, .error_limit = DEFAULT_ERROR_LIMIT, .entry = "main", .optimize = "-O0", .target = target };
	options.include_paths.push(string::tformat("%s/lib", PROGRAMS));
	options.include_paths.push(standard_library());
	options.library_paths = mem::talloc_array(String, 1);
	options.library_paths[0] = standard_library();
	return options;
}

bool library_copied;

<*
 The standard library as the compiler finds it next to itself: `lib` copied to `build/lib`, once.
*>
fn String standard_library()
{
	if (library_copied) return "build/lib";
	library_copied = true;
	// Emptied first: a file moved away from `lib` must not stay found.
	if (try old = path::tnew("build/lib")) (void)path::rmtree(old);
	copy_library("lib", "build/lib");
	return "build/lib";
}

fn void copy_library(String from, String to)
{
	(void)path::mkdir(to, true);
	foreach (entry : path::ls(tmem, path::tnew(from)!!)!!)
	{
		String name = entry.basename();
		String source = string::tformat("%s/%s", from, name);
		String target = string::tformat("%s/%s", to, name);
		if (path::is_dir(path::tnew(source)!!))
		{
			copy_library(source, target);
		}
		else if (name.ends_with(FILE_EXT))
		{
			file::save(target, file::load_temp(source)!!)!!;
		}
	}
}

fn Program parse_text(String source, String target = "linux-x64", Options* extra = null)
{
	Options options = extra ? *extra : default_options(target);
	options.freestanding = true; // Only the ops of the source, without those of `std/crt`.
	return parse_source("t.thrt", source, &options, find_target(target));
}

fn Options test_options(String output = "", String target = "linux-x64", String optimize = "-O0")
{
	Options options = default_options(target);
	options.silent = true;
	options.optimize = optimize;
	options.output = output;
	return options;
}

fn String ir_of(String source, Target* target = find_target("linux-x64"), bool library = false, bool crt = false)
{
	Options options = default_options(target.name);
	options.library = library;
	options.freestanding = !crt;
	Program program = parse_source("t.thrt", source, &options, target);
	if (!library) check_entry(&program, program.entry);
	return generate(&program, &options, target);
}

struct Run
{
	int    code;
	String out;
	String err;
}

int executions;

<*
 Runs `command` until it ends. Its outputs go to files, read once it has ended: a pipe read then would block a
 program that writes more than it holds (64 KiB).
*>
fn Run execute(String[] command, String[] environment = {}, String input = "")
{
	SpawnOptions options = environment.len ? (SpawnOptions)0 : SpawnOptions.INHERIT_ENV;
	// The pid: the language server of the tests is this program again, which runs commands too.
	String base = string::tformat("%s/execute.%d.%d", build_dir(), posix::getpid(), executions++);
	String out_path = string::tformat("%s.out", base);
	String err_path = string::tformat("%s.err", base);
	File out = file::open(out_path, "wb")!!;
	File err = file::open(err_path, "wb")!!;
	Process process = process::spawn(command, options, environment, out: process::bind(libc::fileno(out.file)), err: process::bind(libc::fileno(err.file)))!!;
	defer (void)process.destroy();
	(void)out.close();
	(void)err.close();
	Run run;
	// `join` closes the standard input: the program sees the end of `input`.
	if (input.len) process.write_stdin(input)!!;
	run.code = process.join()!!;
	run.out = (String)file::load_temp(out_path)!!;
	run.err = (String)file::load_temp(err_path)!!;
	(void)file::delete(out_path);
	(void)file::delete(err_path);
	return run;
}

<*
 Foreign architectures run through qemu user emulation; without it they cannot be run.
 An empty runner means the program runs natively.
*>
fn String? runner_for(String target)
{
	if (target == host_target_name()) return "";
	String emulator;
	switch (target)
	{
		case "linux-x86":     emulator = "qemu-i386";
		case "linux-aarch64": emulator = "qemu-aarch64";
		case "linux-riscv64": emulator = "qemu-riscv64";
		case "linux-riscv32": emulator = "qemu-riscv32";
		default:              return MISSING~;
	}
	return find_in_path(emulator);
}

fn String build_dir()
{
	(void)path::mkdir(BUILD, true);
	return BUILD;
}

fn String source_of(String name) => string::tformat("%s/%s.thrt", PROGRAMS, name);

<*
 Compiles a program of test/programs for `target` and runs it. `ran` is false when no
 way to run that architecture exists on this machine.
*>
struct Outcome
{
	bool ran;
	Run  run;
}

fn Outcome build_and_run(String name, String target = "linux-x64", String optimize = "-O0", String[] args = {}, String suffix = "", String[] defines = {}, String input = "")
{
	String output = string::tformat("%s/%s%s_%s", build_dir(), name, suffix, target);
	Options options = test_options(output, target, optimize);
	foreach (define : defines) options.defines.push(define);
	compile(&options, source_of(name), {});
	String? runner = runner_for(target);
	if (catch runner) return { false, {} };
	List{String} command;
	if (runner.len) command.push(runner);
	command.push(output);
	command.push_all(args);
	return { true, execute(command.array_view(), input: input) };
}

<*
 Compares the error output of a run with the file `expected`. With THRUST_BLESS set,
 the file is rewritten with the actual output instead.
*>
fn void expect_err(Run run, String expected)
{
	if (@ok(env::tget_var("THRUST_BLESS"))) file::save(expected, (char[])run.err)!!;
	test::eq(run.err, read_text(expected));
}

fn String read_text(String path)
{
	char[]? data = file::load_temp(path);
	if (catch data) return "";
	return (String)data;
}

fn void the_standard_library_comes_after_the_include_paths() @test
{
	String[] paths = library_paths("/opt/thrust/bin/thrust", "/home/me");
	test::eq(paths.len, 3);
	test::eq(paths[0], "/opt/thrust/bin/lib");
	test::eq(paths[1], "/usr/lib/thrust");
	test::eq(paths[2], "/home/me/.local/lib/thrust");
	test::eq(library_paths("thrust", "").len, 1);
}
