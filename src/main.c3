module thrust;
import std::io, std::io::file, std::io::path, std::os, std::os::env, std::os::process, std::collections, libc;

const int DEFAULT_EXPANSION_LIMIT = 1000;

struct Options
{
	bool         debug;
	bool         silent;
	bool         run;
	bool         flow_graph;
	bool         library;
	bool         shared;
	bool         unsafe_arrays;
	bool         freestanding; // No `std/crt`: the program has its own start.
	bool         lsp;
	int          expansion_limit;
	int          error_limit;
	String       output;
	String       entry;
	bool         entry_set;
	String       target;
	String       optimize;
	List{String} defines;
	List{String} include_paths;
	String[]     library_paths; // Those of the standard library, whose code never warns that a binding hides a name, weak in a library.
	List{String} link_args;
	List{Token*} prelude;   // The macros of a project, `define <name> … end`, read before the root file.
	Package*     package;   // The dependencies of a project, for `addin "<dependency>/<file>"`.
	String       tests;     // The `tests` directory of the project, whose files `thrust test` builds.
	List{String}* test_names; // Filled with the names of the tests of the file.
}

struct Cli
{
	String[] args;
	sz       pos;
}

fn bool Cli.more(&self) => self.pos < self.args.len;

fn String Cli.next(&self) => self.args[self.pos++];

fn String Cli.value(&self, String flag, String what)
{
	if (!self.more()) usage_error(string::tformat("no %s is provided for `%s`", what, flag));
	return self.next();
}

fn void usage()
{
	io::printn(
		"Usage: thrust [OPTIONS] <COMMAND> [ARGS]\n"
		"  OPTIONS:\n"
		"    -debug                Enable debug mode.\n"
		"    -I <path>             Add the path to the include search list\n"
		"    -E <expansion-limit>  Macro and include expansion limit. (Default 1000)\n"
		"    -D<name>              Define a name for #ifdef and #ifndef\n"
		"    --error-limit <n>     Stop after n errors, 0 for no limit. (Default 20)\n"
		"    --explain <code>      Explain an error or a warning, for example E0101, and exit.\n"
		"    --target-list         Print the available targets and exit.\n"
		"    --lsp [OPTIONS]       Run a language server on stdin and stdout. It takes the options\n"
		"                          above, and -e, --target, --unsafe-arrays and --freestanding of -c.\n"
		"  COMMANDS:\n"
		"    compile [OPTIONS] <file> [ARGS]  Compile the program; `-c` is the same\n"
		"    run [OPTIONS] <file> [ARGS]      Compile the program and run it with ARGS\n"
		"      OPTIONS:\n"
		"        -r                  Run the program after successful compilation\n"
		"        -o <file|dir>       Customize the output path\n"
		"        -s                  Silent mode. Don't print any info about compilation phases.\n"
		"        -cf                 Dump the control flow graph of the program in a dot format.\n"
		"        -static             Build a static library instead of an executable\n"
		"        -shared             Build a shared library instead of an executable\n"
		"        -e <entry>          Customize the entry function (Default main)\n"
		"        -z <arg>            Pass an extra argument to the linker\n"
		"        --target <target>   Compile for another target (see --target-list)\n"
		"        --unsafe-arrays     Do not check the bounds of arrays when the program runs\n"
		"        --freestanding      Leave out std/crt: the program defines its own start (_start)\n"
		"        -O0 .. -O5          Optimization level (Default -O0)\n"
		"        -Osize, -Oz         Optimize for size, -Oz for tiny code\n"
		"        -Ofast              Highest optimization, same as -O5\n"
		"    build [--release] [-s] [target]  Build the targets of the project, or one of them\n"
		"    run [--release] [-s] [target] [-- ARGS]\n"
		"                                     Build the executable of the project and run it\n"
		"    clean [-s]                       Remove the build directory of the project\n"
		"    update [-s] [dependency]         Check out the git dependencies again, or one of them,\n"
		"                                     and write their commits to lock.phrt\n"
		"    fetch [-s]                       Clone the git dependencies at the commits of lock.phrt\n"
		"    test [--release] [-s] [filter]   Build the files of tests/ and run their tests\n"
		"    new [lib|exe] [--no-git] [-s] <name>\n"
		"                                     Create a project in the new directory <name>\n"
		"    init [lib|exe] [--no-git] [-s]   Create a project in the current directory\n"
		"    help                             Print this help to stdout and exit with 0 code"
	);
}

fn void usage_error(String message) @noreturn
{
	usage();
	io::eprintfn("[ERROR] %s", message);
	os::exit(1);
}

fn String quote(String arg)
{
	foreach (c : arg) if (!c.is_alnum() && !"@%+=:,./-_".contains_char(c)) return string::tformat("'%s'", arg.treplace("'", "'\"'\"'"));
	return arg.len ? arg : "''";
}

fn void run_command(Options* options, String[] command)
{
	if (!options.silent)
	{
		DString line;
		line.init(tmem);
		foreach (i, part : command)
		{
			if (i) line.append_char(' ');
			line.append(quote(part));
		}
		io::printfn("[CMD] %s", line.str_view());
	}
	int? code = process::run(command, SpawnOptions.INHERIT_STDIO);
	if (catch err = code) die("cannot run `%s`: %s", command[0], err);
	if (code != 0) os::exit(code);
}

fn String output_base(Options* options, String source)
{
	String name = source.file_tbasename()!!.strip_suffix(FILE_EXT);
	String dir = source.path_tdirname()!!;
	if (options.output)
	{
		if (file::is_dir(options.output))
		{
			dir = options.output;
		}
		else
		{
			name = options.output.file_tbasename()!!;
			dir = options.output.path_tdirname()!!;
		}
	}
	return string::tformat("%s/%s", dir, name);
}

fn String optimization_flag(String flag)
{
	switch (flag)
	{
		case "-Osize": return "-Os";
		case "-Ofast": return "-O5";
		case "-Os": case "-Oz": case "-O0": case "-O1": case "-O2": case "-O3": case "-O4": case "-O5": return flag;
		default: return "";
	}
}

fn void build(Options* options, Target* target, String ll, String base)
{
	// shortcut: c3c 0.8.6 has no size for the C types of this system and stops on any program, remove when a c3c builds it.
	if (target.name == "mcu-x86") die("c3c cannot build for the target `mcu-x86`: it stops on every program, a bug of c3c. `elf-x86` is the closest target, with the usual C calling convention of x86");
	String objects = string::tformat("%s.obj", base);
	List{String} command;
	command.push_all({ "c3c", "-q", options.optimize, "--use-stdlib=no", "--no-entry", "--obj-out", objects });
	command.push("--link-libc=no");
	if (options.target.len) command.push_all({ "--target", options.target });
	foreach (arg : options.link_args) command.push_all({ "-z", arg });
	if (!options.library) command.push("--reloc=none");
	// Linux runs on chips with floats, bare metal often on chips without.
	if (target.arch == RISCV32) command.push(target.linux ? "--riscv-cpu=rvgc" : "--riscv-cpu=rvimac");
	// Without optimization LLVM runs out of registers on AVR when a call goes through a pointer.
	if (target.arch_name == "avr" && options.optimize == "-O0") command.push("--optlevel=less");
	if (options.library) command.push_all({ "--no-headers", "--header-output", objects });
	String verb = options.library ? (options.shared ? "dynamic-lib" : "static-lib") : "compile";
	command.push_all({ "-o", base, verb, ll });
	run_command(options, command.array_view());
	if (try objects_path = path::tnew(objects)) (void)path::rmtree(objects_path);
}

fn int compile(Options* options, String source, String[] program_args)
{
	String target_name = options.target.len ? options.target : host_target_name();
	Target* target = find_target(target_name);
	if (!target) usage_error(string::tformat("unknown target `%s`, see --target-list", target_name));
	if (options.run && !options.library && target_name != host_target_name()) die("cannot run a program built for the target `%s`", target_name);
	String base = output_base(options, source);
	Program program = parse_file(source, options, target);
	foreach (arg : program.link_args) options.link_args.push(arg);
	if (!options.library) check_entry(&program, program.entry);
	// Stops on errors, before a function that failed reaches the graph or the IR.
	String ir = generate(&program, options, target);
	print_diagnostics();
	if (options.flow_graph)
	{
		String dot = string::tformat("%s.dot", base);
		if (!options.silent) io::printfn("[INFO] Generating %s", dot);
		file::save(dot, (char[])flow_graph(&program))!!;
		run_command(options, { "dot", "-Tsvg", "-O", dot });
	}
	String ll = string::tformat("%s.ll", base);
	if (!options.silent) io::printfn("[INFO] Generating %s", ll);
	file::save(ll, (char[])ir)!!;
	build(options, target, ll, base);
	if (!options.run || options.library) return 0;
	List{String} execution;
	execution.push(base);
	execution.push_all(program_args);
	run_command(options, execution.array_view());
	return 0;
}

fn int main(String[] args) => command_line(args);

fn int command_line(String[] args)
{
	Options options = { .expansion_limit = DEFAULT_EXPANSION_LIMIT, .error_limit = DEFAULT_ERROR_LIMIT, .entry = "main", .optimize = "-O0" };
	Cli cli = { .args = args[1..] };
	while (cli.more())
	{
		String flag = cli.next();
		if (flag == "-debug")
		{
			options.debug = true;
		}
		else if (flag.starts_with("-D"))
		{
			String name = flag[2..];
			if (!name.len) usage_error("no name is provided for `-D`");
			foreach (c : name) if (!c.is_alnum() && c != '_') usage_error(string::tformat("`-D` takes a plain name without a value, got `%s`", name));
			options.defines.push(name);
		}
		else if (flag == "--explain")
		{
			String id = cli.value(flag, "code");
			Code? code = find_code(id);
			if (catch code) usage_error(string::tformat("unknown error code `%s`", id));
			String? section = explanation(code);
			if (catch section) die("the code `%s` has no explanation yet", id);
			print_explanation(section);
			return 0;
		}
		else if (flag == "--lsp")
		{
			options.lsp = true;
		}
		// The server takes the options of the compilations that it runs.
		else if (options.lsp && flag == "-e")
		{
			options.entry = cli.value(flag, "entry function");
			options.entry_set = true;
		}
		else if (options.lsp && flag == "--target")
		{
			options.target = cli.value(flag, "target");
		}
		else if (options.lsp && flag == "--unsafe-arrays")
		{
			options.unsafe_arrays = true;
		}
		else if (options.lsp && flag == "--freestanding")
		{
			options.freestanding = true;
		}
		else if (flag == "--target-list")
		{
			print_targets();
			return 0;
		}
		else if (flag == "-I")
		{
			options.include_paths.push(cli.value(flag, "path"));
		}
		else if (flag == "--error-limit")
		{
			int? limit = cli.value(flag, "value").to_int();
			if (catch limit) usage_error("the value of `--error-limit` must be an integer");
			if (limit < 0) usage_error("the value of `--error-limit` must be 0 or more");
			options.error_limit = limit;
		}
		else if (flag == "-E")
		{
			int? limit = cli.value(flag, "value").to_int();
			if (catch limit) usage_error("the value of `-E` must be an integer");
			options.expansion_limit = limit;
		}
		else
		{
			cli.pos--;
			break;
		}
	}
	// After the directories of `-I`, and of a project.
	String home = env::get_home_dir(tmem) ?? "";
	String[] library = library_paths(executable_path(args[0]) ?? "", home);
	String[] rest = cli.args[cli.pos..];
	if (rest.len && (rest[0] == "new" || rest[0] == "init")) return create_project(rest[0], &options, rest[1..]);
	if (rest.len && (rest[0] == "build" || rest[0] == "clean" || rest[0] == "update" || rest[0] == "fetch" || rest[0] == "test" || (rest[0] == "run" && !names_a_file(rest[1..]))))
	{
		return project_command(rest[0], &options, library, rest[1..]);
	}
	if (options.lsp)
	{
		// After the directories of a project, which each file may have.
		editor_library = library;
		options.library_paths = library;
		if (cli.more()) usage_error(string::tformat("unknown option `%s` for `--lsp`", cli.next()));
		if (options.target.len && !find_target(options.target)) usage_error(string::tformat("unknown target `%s`, see --target-list", options.target));
		return serve(&options, io::stdin(), io::stdout());
	}
	options.include_paths.push_all(library);
	options.library_paths = library;
	if (options.debug) io::printn("[INFO] Debug mode is enabled");
	if (!cli.more()) usage_error("no command is provided");
	String subcommand = cli.next();
	switch (subcommand)
	{
		case "help":
			usage();
			return 0;
		case "-c":
		case "compile":
		case "run":
			if (subcommand == "run") options.run = true;
			String source;
			while (cli.more() && !source.len)
			{
				String flag = cli.next();
				switch (flag)
				{
					case "-r":      options.run = true;
					case "-s":      options.silent = true;
					case "-cf":     options.flow_graph = true;
					case "-static": options.library = true;
					case "-shared":
						options.library = true;
						options.shared = true;
					case "-o":       options.output = cli.value(flag, "argument");
					case "-z":       options.link_args.push(cli.value(flag, "argument"));
					case "-e":
						options.entry = cli.value(flag, "entry function");
						options.entry_set = true;
					case "--target": options.target = cli.value(flag, "target");
					case "--unsafe-arrays": options.unsafe_arrays = true;
					case "--freestanding": options.freestanding = true;
					default:
						String level = optimization_flag(flag);
						if (level.len)
						{
							options.optimize = level;
						}
						else
						{
							source = flag;
						}
				}
			}
			if (!source.len) usage_error("no input file is provided for the compilation");
			return compile(&options, source, cli.args[cli.pos..]);
		default:
			usage_error(string::tformat("unknown command `%s`", subcommand));
	}
}

// Whether `run` compiles a file rather than a project: one of its arguments before `--` is a source.
fn bool names_a_file(String[] args)
{
	foreach (arg : args)
	{
		if (arg == "--") return false;
		if (arg.ends_with(FILE_EXT)) return true;
	}
	return false;
}

<*
 Where `addin` looks for the standard library after the directories of `-I`: `lib` next to the
 compiler, then the system and the user installations.
*>
fn String[] library_paths(String executable, String home)
{
	List{String} paths;
	paths.tinit();
	if (executable.contains("/")) paths.push(string::tformat("%s/lib", executable.path_tdirname()!!));
	paths.push("/usr/lib/thrust");
	if (home.len) paths.push(string::tformat("%s/.local/lib/thrust", home));
	return paths.array_view();
}

<*
 The path of the running compiler: `/proc/self/exe` where it exists, else the name it was started with.
*>
fn String? executable_path(String started)
{
	$if !env::WIN32:
		char[4096] buffer;
		sz length = libc::readlink("/proc/self/exe", &buffer, (int)buffer.len);
		if (length > 0) return ((String)buffer[:length]).tcopy();
	$endif
	if (!started.contains("/")) return NOT_FOUND~;
	return started;
}
