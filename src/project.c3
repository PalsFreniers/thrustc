module thrust;
import std::io, std::io::file, std::io::path, std::os::env, std::os::process, std::collections, std::sort;

const String PROJECT_FILE = "project.phrt";

<*
 A target of `project.phrt`: what one root file builds, and how. The `project` block has the same
 settings, which every target starts from.
*>
struct Build
{
	Token*       name;
	String       kind;     // `executable`, `static_library` or `shared_library`.
	String       main;     // The root file, from the directory of the project.
	String       entry;
	String       optimize; // The level of the release profile, `-O2`.
	String       platform;
	String       output;
	bool         unsafe_arrays;
	bool         freestanding;
	List{Token*} macros;   // `define <name> … end`, given to the program, words and all.
	List{String} includes;
	List{Token*} links;    // `link_arg`, with their places for the errors.
}

<*
 `dependency <name> path "<directory>" end` or `dependency <name> git "<url>" tag "<tag>" end`: another
 project, whose library the files of this one reach with `addin "<name>/<file>"`.
*>
struct DependencyBlock
{
	Token* name;
	Token* path;
	Token* git;
	Token* kind;      // `tag`, `branch` or `commit`; none for the default branch.
	Token* revision;
	Token* version;   // The versions of its project that are accepted, such as `^1.2`.
}

struct Dependency
{
	String   name;
	Package* package;
}

<*
 The files of a project, or of the library of one of its dependencies: where `addin` looks for them.
*>
struct Package
{
	bool             is_dependency;
	String           root;          // The root file of the library of a dependency.
	String[]         search_paths;  // Its `addin` directories, the directory of its root file, the standard library.
	List{Dependency} dependencies;  // Its own only: those of a dependency are not seen by the project.
	List{Token*}     links;         // The `link_arg` of the library of a dependency.
	String           version;       // The `version` of its project.
}

struct Project
{
	String      root;
	String      file;
	String      name;
	String      version;
	Build       common;
	List{Build} builds;
	List{DependencyBlock} dependencies;
}

const String[] PROJECT_BLOCKS = { "project", "executable", "static_library", "shared_library", "dependency" };
const String[] PROJECT_SETTINGS = { "version", "main", "entry", "optimize", "unsafe_arrays", "freestanding", "define", "addin", "link_arg", "platform", "output" };

<*
 The `project.phrt` of `directory`, the current one by default, or of the closest directory above it.
*>
fn String? find_project(String directory = "")
{
	if (!directory.len)
	{
		Path? start = path::tcwd();
		if (catch start) return NOT_FOUND~;
		directory = (String)start;
	}
	while (true)
	{
		String candidate = string::tformat("%s/%s", directory, PROJECT_FILE);
		if (file::is_file(candidate)) return candidate;
		if (directory == "/" || !directory.len) return NOT_FOUND~;
		directory = directory.path_tdirname() ?? "/";
	}
}

<*
 Reads `project.phrt` with the lexer and the preprocessor of the language, for the host.
*>
fn Project read_project(String file, Options* options)
{
	Parser* parser = project_parser(file, options);
	Project project = { .root = file.path_tdirname()!!, .file = file };
	while (try token = parser.next()) project.block(parser, token);
	if (!project.builds.len())
	{
		report_at({ file, 1, 1, 0 }, PROJECT_TARGET, "the project has no target");
		help("add one, for example `executable demo as main \"src/main.thrt\" end`");
		abort_compilation();
	}
	return project;
}

<*
 A parser of `file` for the host, which keeps the text of the files read before, which their errors quote,
 and the diagnostics given before.
*>
fn Parser* project_parser(String file, Options* options)
{
	Compilation* before = compilation;
	compilation = null;
	Parser* parser = new_parser(file, options, find_target(host_target_name()));
	before.sources.@each(; String name, String text) { compilation.add_source(name, text); };
	// The warnings about the dependencies read before, for the editor.
	foreach (diagnostic : before.diagnostics) compilation.add(diagnostic);
	before.memory.free();
	alloc::free(&allocators::LIBC_ALLOCATOR, before);
	parser.push_file(file, read_source(file));
	compilation.recovery = null;
	return parser;
}

<*
 The next word of the block `opener`, or null at its `end`.
*>
fn Token* block_word(Parser* parser, Token* opener)
{
	Token*? next = parser.next();
	if (catch next)
	{
		report(opener, UNCLOSED_BLOCK, "the `%s` block is never closed", opener.text);
		help("close it with `end`, every block ends with one");
		abort_compilation();
	}
	return next.kind == KEYWORD && next.keyword == END ? null : next;
}

<*
 The `as` that starts the settings of a block, after its header `opener … name`.
*>
fn void expect_as(Parser* parser, Token* opener, Token* name)
{
	Token*? next = parser.next();
	if (try next && next.kind == KEYWORD && next.keyword == AS) return;
	report(name, PROJECT_BLOCK, "the `%s` block needs `as` after `%s`", opener.text, name.text);
	if (try next) note(next.loc, "found %s here", next.kind.label);
	help("write it as `%s %s as … end`, like a function", opener.text, name.text);
	abort_compilation();
}

fn void Project.block(&self, Parser* parser, Token* token)
{
	switch (token.text)
	{
		case "project":
			if (self.name.len) project_error(token, PROJECT_TARGET, "the project already has a `project` block", "write the name and the common settings of the project in one block");
			Token* name = project_value(parser, token, STR, "a string, the name of the project");
			self.name = name.str;
			expect_as(parser, token, name);
			self.settings(parser, token, &self.common, true);
		case "executable":
		case "static_library":
		case "shared_library":
			Token* name = project_value(parser, token, WORD, "a name, the name of the target");
			foreach (&other : self.builds)
			{
				if (other.name.text != name.text) continue;
				report(name, PROJECT_TARGET, "the target `%s` is already defined", name.text);
				note(other.name.loc, "first defined here");
				help("give every target its own name");
				abort_compilation();
			}
			Build build = { .name = name, .kind = token.text };
			expect_as(parser, token, name);
			self.settings(parser, token, &build, false);
			if (!build.main.len && !self.common.main.len) project_error(name, PROJECT_TARGET, string::tformat("the target `%s` has no root file", name.text), "name it with `main`, for example `main \"src/main.thrt\"`");
			self.builds.push(build);
		case "dependency":
			self.dependency(parser, token);
		default:
			report(token, PROJECT_BLOCK, "`%s` is not a block of a project", token.text);
			suggest(token.text, PROJECT_BLOCKS);
			help("a project has a `project` block, targets (`executable`, `static_library` and `shared_library`) and `dependency` blocks");
			abort_compilation();
	}
}

fn void Project.dependency(&self, Parser* parser, Token* keyword)
{
	Token* name = project_value(parser, keyword, WORD, "a name, the first folder of its files in `addin`");
	foreach (&other : self.dependencies)
	{
		if (other.name.text != name.text) continue;
		report(name, PROJECT_DEPENDENCY, "the dependency `%s` is already declared", name.text);
		note(other.name.loc, "first declared here");
		help("declare every dependency once");
		abort_compilation();
	}
	DependencyBlock block = { .name = name };
	expect_as(parser, keyword, name);
	while (Token* word = block_word(parser, keyword))
	{
		switch (word.text)
		{
			case "path": block.path = project_value(parser, word, STR, "a string, the directory of the project of the dependency");
			case "git":  block.git = project_value(parser, word, STR, "a string, the url of the git repository of the dependency");
			case "tag":
			case "branch":
			case "commit":
				if (block.kind) project_error(word, PROJECT_SETTING, string::tformat("the dependency `%s` already has a `%s`", name.text, block.kind.text), "give one of `tag`, `branch` and `commit`, or none for the default branch");
				block.kind = word;
				block.revision = project_value(parser, word, STR, string::tformat("a string, the %s to check out", word.text));
			case "version":
				block.version = project_value(parser, word, STR, "a string, the versions of the project that are accepted, such as \"^1.2\"");
				int[3] lower, upper;
				if (!version_range(block.version.str, &lower, &upper)) project_error(block.version, PROJECT_SETTING, string::tformat("`%s` is not a version requirement", block.version.str), "write `1.2` or `^1.2` for the compatible versions, `~1.2` for 1.2.*, `=1.2.3` for one version, `>=1.2` for any later one");
			default:
				report(word, PROJECT_SETTING, "`%s` is not a setting of a dependency", word.text);
				help("a dependency is found with `path \"<directory>\"`, the directory of its project, or with `git \"<url>\"` and one of `tag`, `branch` and `commit`");
				abort_compilation();
		}
	}
	if (!block.path && !block.git) project_error(name, PROJECT_DEPENDENCY, string::tformat("the dependency `%s` has no `path` and no `git`", name.text), "give the directory of its project, for example `path \"../shapes\"`, or the url of its repository, `git \"https://…\"`");
	if (block.path && block.git) project_error(block.git, PROJECT_DEPENDENCY, string::tformat("the dependency `%s` has both a `path` and a `git`", name.text), "keep one: `path` for a project on this disk, `git` for a repository");
	if (block.kind && !block.git) project_error(block.kind, PROJECT_DEPENDENCY, string::tformat("`%s` belongs to a git dependency", block.kind.text), "give the url of its repository with `git`, or remove it");
	if (block.git && is_ssh_url(block.git.str))
	{
		warn(block.git, SSH_DEPENDENCY, "the git dependency `%s` is cloned over ssh, which needs a key that the host knows", name.text);
		help("give its https url: a public repository rarely lets anyone in over ssh");
	}
	self.dependencies.push(block);
}

<*
 Whether git reaches `url` over ssh: `ssh://`, `git+ssh://`, or `user@host:path`, a `:` before any `/` without `://`.
*>
fn bool is_ssh_url(String url)
{
	if (url.starts_with("ssh://") || url.starts_with("git+ssh://")) return true;
	if (url.contains("://")) return false;
	sz? colon = url.index_of_char(':');
	if (catch colon) return false;
	sz? slash = url.index_of_char('/');
	if (catch slash) return true;
	return colon < slash;
}

fn void project_error(Token* token, Code code, String message, String advice) @noreturn
{
	report(token, code, "%s", message);
	help("%s", advice);
	abort_compilation();
}

fn Token* project_value(Parser* parser, Token* setting, TokenKind kind, String what)
{
	Token*? value = parser.next();
	if (try value && value.kind == kind) return value;
	report(setting, PROJECT_SETTING, "`%s` takes %s", setting.text, what);
	if (try value) note(value.loc, "found %s here", value.kind.label);
	help("write it right after `%s`", setting.text);
	abort_compilation();
}

<*
 The settings of a block, up to its `end`.
*>
fn void Project.settings(&self, Parser* parser, Token* opener, Build* build, bool common)
{
	while (Token* word = block_word(parser, opener))
	{
		switch (word.text)
		{
			case "version":
				if (!common) project_error(word, PROJECT_SETTING, "`version` belongs to the `project` block", "move it to `project \"<name>\" as … end`");
				self.version = project_value(parser, word, STR, "a string, such as \"0.1.0\"").str;
			case "main":     build.main = project_value(parser, word, STR, "a string, the path of the root file").str;
			case "entry":    build.entry = project_value(parser, word, WORD, "a name, the entry function").text;
			case "addin":    build.includes.push(project_value(parser, word, STR, "a string, a directory where the `addin` of the program look").str);
			case "link_arg": build.links.push(project_value(parser, word, STR, "a string, an argument of the linker"));
			case "output":   build.output = project_value(parser, word, STR, "a string, the name of the output").str;
			case "unsafe_arrays": build.unsafe_arrays = true;
			case "freestanding": build.freestanding = true;
			case "define":
				// A macro of the program: its words are read now and given to the parser of each file.
				build.macros.push(word);
				build.macros.push(project_value(parser, word, WORD, "a name, the name of the macro"));
				int depth = 1;
				while (depth)
				{
					Token*? next = parser.next();
					if (catch next)
					{
						report(word, UNCLOSED_BLOCK, "the `define` block is never closed");
						help("close it with `end`, every block ends with one");
						abort_compilation();
					}
					build.macros.push(next);
					if (next.kind != KEYWORD) continue;
					if (next.keyword == END) depth--;
					if (opens_block(next.keyword)) depth++;
				}
			case "platform":
				Token* platform = project_value(parser, word, STR, "a string, a target of `--target-list`");
				if (!find_target(platform.str)) project_error(platform, PROJECT_SETTING, string::tformat("unknown platform `%s`", platform.str), "see `thrust --target-list`");
				build.platform = platform.str;
			case "optimize":
				Token*? level = parser.next();
				String flag;
				if (try level)
				{
					if (level.kind == INT && level.number >= 0 && level.number <= 5) flag = string::tformat("-O%d", level.number);
					if (level.kind == WORD) flag = level.text == "size" ? "-Os" : level.text == "tiny" ? "-Oz" : level.text == "fast" ? "-O5" : "";
				}
				if (!flag.len) project_error(word, PROJECT_SETTING, "`optimize` takes a level from 0 to 5, `size`, `tiny` or `fast`", "for example `optimize 2`");
				build.optimize = flag;
			default:
				report(word, PROJECT_SETTING, "`%s` is not a setting of %s", word.text, common ? "the project" : "a target");
				suggest(word.text, PROJECT_SETTINGS);
				help("the settings are `main`, `entry`, `optimize`, `unsafe_arrays`, `freestanding`, `define`, `addin`, `link_arg`, `platform` and `output`%s", common ? ", and `version` for the project" : "");
				abort_compilation();
		}
	}
}

fn Build* Project.find(&self, String name)
{
	foreach (&build : self.builds) if (build.name.text == name) return build;
	return null;
}

fn String Project.path(&self, String relative) => relative.starts_with("/") ? relative : string::tformat("%s/%s", self.root, relative);

<*
 The options of a build of `build`: the global options, then those of the project, then those of the target.
*>
fn Options Project.options(&self, Build* build, Options* global, String[] library, bool release, bool offline = false)
{
	Options options = *global;
	options.include_paths = {};
	options.defines = {};
	options.prelude = {};
	options.link_args = {};
	options.include_paths.tinit();
	options.defines.tinit();
	options.prelude.tinit();
	options.link_args.tinit();
	options.include_paths.push_all(global.include_paths.array_view());
	options.defines.push_all(global.defines.array_view());
	options.link_args.push_all(global.link_args.array_view());
	options.library = build.kind != "executable";
	options.shared = build.kind == "shared_library";
	options.debug = global.debug || !release;
	// A target sets the level of the release profile; the debug profile is not optimized.
	options.optimize = release ? "-O3" : "-O0";
	foreach (part : (Build*[2]){ &self.common, build })
	{
		if (part.entry.len)
		{
			options.entry = part.entry;
			options.entry_set = true;
		}
		if (release && part.optimize.len) options.optimize = part.optimize;
		if (part.platform.len) options.target = part.platform;
		if (part.unsafe_arrays) options.unsafe_arrays = true;
		if (part.freestanding) options.freestanding = true;
		foreach (include : part.includes) options.include_paths.push(self.path(include));
		options.prelude.push_all(part.macros.array_view());
	}
	// The directory of the root file, then the standard library.
	options.include_paths.push(self.main(build).path_tdirname()!!);
	options.include_paths.push_all(library);
	options.library_paths = library;
	options.package = self.package(global, library, offline: offline);
	// The arguments of the linker of the target, then those of the libraries of the dependencies, once each.
	List{Token*} links;
	links.tinit();
	foreach (part : (Build*[2]){ &self.common, build }) links.push_all(part.links.array_view());
	List{Package*} seen;
	seen.tinit();
	options.package.add_links(&links, &seen);
	check_links(links.array_view());
	foreach (link : links) if (!options.link_args.contains(link.str)) options.link_args.push(link.str);
	String profile = release ? "release" : "debug";
	String directory = string::tformat("%s/build/%s", self.root, profile);
	String output = build.output.len ? build.output : self.common.output.len ? self.common.output : build.name.text;
	options.output = string::tformat("%s/%s", directory, output);
	return options;
}

fn String Project.main(&self, Build* build) => self.path(build.main.len ? build.main : self.common.main);

fn int Project.compile(&self, Build* build, Options* global, String[] library, bool release, String[] program_args)
{
	Options options = self.options(build, global, library, release);
	(void)path::mkdir(options.output.path_tdirname()!!, true);
	String main = self.main(build);
	if (!file::is_file(main)) die("the root file `%s` of the target `%s` does not exist", main, build.name.text);
	if (!options.silent) io::printfn("[INFO] Building %s (%s)", build.name.text, release ? "release" : "debug");
	return compile(&options, main, program_args);
}

<*
 `thrust build [--release] [-s] [target]`, `thrust run [--release] [-s] [target] [-- args]`,
 `thrust clean [-s]`, `thrust update [-s] [dependency]` and `thrust test [--release] [-s] [filter]`, for the
 project of the current directory.
*>
fn int project_command(String command, Options* options, String[] library, String[] args)
{
	bool release;
	String name;
	String[] program_args;
	foreach (i, arg : args)
	{
		if (arg == "--" && command == "run")
		{
			program_args = args[i + 1..];
			break;
		}
		switch (arg)
		{
			case "--release": release = true;
			case "-s":        options.silent = true;
			default:
				if (arg.starts_with("-") || name.len || command == "clean" || command == "fetch") usage_error(string::tformat("unknown argument `%s` for `%s`", arg, command));
				name = arg;
		}
	}
	String? file = find_project();
	if (catch file) die("no `%s` in this directory or above it: `thrust %s` builds a project", PROJECT_FILE, command);
	Project project = read_project(file, options);
	// The compilation of a target starts its own diagnostics: those of `project.phrt` are shown first.
	// shortcut: the warnings of the project files of the dependencies are shown only with an error, until one matters.
	if (count(WARNING)) print_diagnostics();
	switch (command)
	{
		case "clean":
			String directory = project.path("build");
			if (!file::is_dir(directory)) return 0;
			if (!options.silent) io::printfn("[INFO] Removing %s", directory);
			path::rmtree(path::tnew(directory)!!)!!;
			return 0;
		case "update":
			project.package(options, library, name.len ? name : "*");
			return 0;
		case "fetch":
			project.package(options, library);
			return 0;
		case "test":
			return project.test(options, library, release, name);
		case "build":
			if (name.len) return project.compile(project.named(name), options, library, release, {});
			foreach (&build : project.builds) project.compile(build, options, library, release, {});
			return 0;
		default:
			Build* build = name.len ? project.named(name) : project.executable();
			if (build.kind != "executable") die("the target `%s` is a %s, only an executable runs", name, build.kind.treplace("_", " "));
			options.run = true;
			return project.compile(build, options, library, release, program_args);
	}
}

<*
 `thrust test`: builds each file of `tests/` with the directories of the targets, then runs each of its
 tests whose name contains `filter` in a process of its own.
*>
fn int Project.test(&self, Options* global, String[] library, bool release, String filter)
{
	String directory = self.path("tests");
	if (!file::is_dir(directory)) die("the project has no `tests` directory: `thrust test` runs the `test` blocks of its files");
	List{String} files;
	files.tinit();
	foreach (entry : path::ls(tmem, path::tnew(directory)!!)!!)
	{
		String name = entry.basename();
		if (name.ends_with(".thrt") && file::is_file(string::tformat("%s/%s", directory, name))) files.push(name);
	}
	quicksort(files.array_view(), fn int(String a, String b) => a.compare_to(b));
	Build build = self.every_target();
	int passed;
	int failed;
	foreach (file : files)
	{
		Options options = self.test_options(&build, global, library, release, file);
		(void)path::mkdir(options.output.path_tdirname()!!, true);
		options.silent = true;
		List{String} names;
		names.tinit();
		options.test_names = &names;
		compile(&options, self.main(&build), {});
		foreach (i, name : names)
		{
			if (!name.contains(filter)) continue;
			Process process = process::spawn({ options.output, string::tformat("%d", i) }, SpawnOptions.INHERIT_ENV | SpawnOptions.STDERR_TO_STDOUT, out: process::CAPTURE)!!;
			DString output;
			output.tinit();
			char[4096] buffer;
			while (true)
			{
				sz read = process.read_stdout(&buffer, buffer.len) ?? 0;
				if (!read) break;
				output.append((String)buffer[:read]);
			}
			int code = process.join() ?? -1;
			(void)process.destroy();
			if (code == 0)
			{
				passed++;
				if (!global.silent) io::printfn("test tests/%s: %s ... ok", file, name);
				continue;
			}
			failed++;
			io::printfn("test tests/%s: %s ... FAILED", file, name);
			io::print(output.str_view());
			if (code != 102) io::printfn("exit code %d", code);
		}
	}
	io::printfn("%d passed, %d failed", passed, failed);
	return failed ? 1 : 0;
}

<*
 A target of the directories of every target, with the settings of the `project` block: for the files of
 `tests/`, and for the files of no target.
*>
fn Build Project.every_target(&self)
{
	Build build = { .kind = "executable", .name = mem::tnew(Token, { .text = self.name.len ? self.name : "project" }) };
	foreach (&target : self.builds)
	{
		build.includes.push_all(target.includes.array_view());
		build.includes.push(self.main(target).path_tdirname()!!);
	}
	return build;
}

<*
 The options of the file `file` of `tests/`, built as a program whose entry runs its tests.
*>
fn Options Project.test_options(&self, Build* build, Options* global, String[] library, bool release, String file, bool offline = false)
{
	String stem = file[:file.len - 5];
	build.name = mem::tnew(Token, { .text = stem });
	build.main = string::tformat("tests/%s", file);
	build.output = string::tformat("tests/%s", stem);
	Options options = self.options(build, global, library, release, offline);
	options.entry = "__tests";
	options.entry_set = true;
	options.tests = canonical_path(self.path("tests"));
	return options;
}

fn Build* Project.named(&self, String name)
{
	Build* build = self.find(name);
	if (build) return build;
	List{String} names;
	names.tinit();
	foreach (&other : self.builds) names.push(other.name.text);
	die("the project has no target `%s`; its targets are %s", name, quoted_list(names.array_view()));
}

fn Build* Project.executable(&self)
{
	List{String} names;
	names.tinit();
	foreach (&build : self.builds) if (build.kind == "executable") names.push(build.name.text);
	if (!names.len()) die("the project has no executable to run");
	if (names.len() > 1) die("the project has several executables, name the one to run: %s", quoted_list(names.array_view()));
	return self.find(names[0]);
}

fn String quoted_list(String[] names)
{
	DString text;
	text.tinit();
	foreach (i, name : names) text.appendf(i ? ", `%s`" : "`%s`", name);
	return text.str_view();
}

fn String? find_in_path(String name)
{
	String paths = env::tget_var("PATH")!;
	foreach (directory : paths.tsplit(":"))
	{
		String candidate = string::tformat("%s/%s", directory, name);
		if (file::is_file(candidate)) return candidate;
	}
	return MISSING~;
}

<*
 `thrust new [lib|exe] <name>` and `thrust init [lib|exe]`: a project with one target, an executable by
 default, in a git repository when git is there.
*>
fn int create_project(String command, Options* options, String[] args)
{
	bool library;
	bool git = true;
	String name;
	foreach (i, arg : args)
	{
		switch
		{
			case i == 0 && (arg == "lib" || arg == "exe"): library = arg == "lib";
			case arg == "--no-git": git = false;
			case arg == "-s": options.silent = true;
			case !arg.starts_with("-") && !name.len && command == "new": name = arg;
			default: usage_error(string::tformat("unknown argument `%s` for `%s`", arg, command));
		}
	}
	String directory = name;
	if (command == "new")
	{
		if (!name.len) usage_error("`new` takes the name of the project");
		if (file::exists(name)) die("`%s` already exists: `thrust init` creates a project in an existing directory", name);
	}
	else
	{
		directory = ".";
		name = (String)path::tcwd()!!.basename();
		if (file::exists(PROJECT_FILE)) die("this directory already has a `%s`", PROJECT_FILE);
	}
	if (!is_identifier(name)) die("`%s` is not a name of thrust: a project is named with letters, digits and `_`, not starting with a digit", name);
	String source = library ? string::tformat("src/%s.thrt", name) : "src/main.thrt";
	path::mkdir(string::tformat("%s/src", directory), true)!!;
	String kind = library ? "static_library" : "executable";
	file::save(string::tformat("%s/%s", directory, PROJECT_FILE), (char[])string::tformat("project \"%s\" as version \"0.1.0\" end\n\n%s %s as\n  main \"%s\"\nend\n", name, kind, name, source))!!;
	String code = library
		? string::tformat("// The library %s: its names are in its namespace, such as `%s::add`.\nnamespace %s\n  fn add int a int b -> int as a b + end\nend\n", name, name, name)
		: string::tformat("// The program %s: `thrust run` builds it and runs `main`.\naddin \"std/io\"\nuse std\n\nfn main -> int as\n  \"Hello, world!\" :println\n  0\nend\n", name);
	String file = string::tformat("%s/%s", directory, source);
	if (!file::exists(file)) file::save(file, (char[])code)!!;
	if (library)
	{
		// A first test, so that `thrust test` works right away.
		path::mkdir(string::tformat("%s/tests", directory), true)!!;
		String test = string::tformat("%s/tests/%s.thrt", directory, name);
		String tests = string::tformat("// The tests of %s: `thrust test` runs them.\naddin \"%s\"\n\ntest \"add\"\n  assert \"2 and 3 make 5\" 2 3 %s::add 5 = end\nend\n", name, name, name);
		if (!file::exists(test)) file::save(test, (char[])tests)!!;
	}
	String ignore = string::tformat("%s/.gitignore", directory);
	if (!file::exists(ignore)) file::save(ignore, (char[])"build/\n")!!;
	if (git && @ok(find_in_path("git")))
	{
		// Not inside a repository already, as a project of a larger one.
		int inside = process::run({ "git", "-C", directory, "rev-parse", "--is-inside-work-tree" }) ?? 1;
		if (inside != 0) (void)process::run({ "git", "init", "-q", directory });
	}
	if (!options.silent) io::printfn("[INFO] Created the %s `%s` in %s", library ? "library" : "executable", name, directory);
	return 0;
}

const String LOCK_FILE = "lock.phrt";

<*
 A block of `lock.phrt`: the commit a git dependency was checked out at, and what it was asked for.
*>
struct Locked
{
	String name;
	String url;
	String kind;     // `tag`, `branch` or `commit` (written `revision`), empty for the default branch.
	String revision;
	String commit;
}

fn bool Locked.matches(&self, DependencyBlock* block)
{
	if (self.url != block.git.str) return false;
	if (!block.kind) return !self.kind.len;
	return self.kind == block.kind.text && self.revision == block.revision.str;
}

<*
 The dependencies of a project and of its dependencies, each read once; the git ones are cloned in
 `build/deps` of the project, at the commits of its `lock.phrt`.
*>
struct Source
{
	Token* place;
	String directory;
}

struct Resolver
{
	Options*                          options;
	String[]                          library;
	String                            root;
	List{String}                      loading;
	HashMap{String, Package*}         known;
	HashMap{String, DependencyBlock*} fetched;
	HashMap{String, Source}           sources;  // The directory of each dependency name in the graph.
	HashMap{String, Locked}           locked;
	List{Locked}                      lock;
	String                            update;  // The dependency `thrust update` re-resolves, `*` for all.
	bool                              offline; // For the editor: the clones that exist, without the network.
}

<*
 The package of the project: its dependencies, and theirs. `update` is the git dependency to check out
 again, `*` for all of them.
*>
fn Package* Project.package(&self, Options* options, String[] library, String update = "", bool offline = false)
{
	Resolver resolver = { .options = options, .library = library, .root = canonical_path(self.root), .update = update, .offline = offline };
	resolver.loading.tinit();
	resolver.known.tinit();
	resolver.sources.tinit();
	resolver.fetched.tinit();
	resolver.lock.tinit();
	resolver.loading.push(resolver.root);
	String lock = self.path(LOCK_FILE);
	resolver.locked = read_lock(lock, options);
	Package* package = mem::tnew(Package);
	self.add_dependencies(package, &resolver);
	if (offline) return package;
	if (update.len && update != "*" && !resolver.fetched.has_key(update)) die("the project has no git dependency `%s`", update);
	DString text;
	text.tinit();
	text.append("// Written by thrust: the commits of the git dependencies. Keep it with the project, `thrust update` changes it.\n");
	foreach (&entry : resolver.lock)
	{
		text.appendf("\nlocked %s as\n  git %s\n", entry.name, quoted(entry.url));
		// The commit that was asked is written `revision`: `commit` is the one checked out.
		if (entry.kind.len) text.appendf("  %s %s\n", entry.kind == "commit" ? "revision" : entry.kind, quoted(entry.revision));
		text.appendf("  commit \"%s\"\nend\n", entry.commit);
	}
	String old = (String)file::load_temp(lock) ?? "";
	if ((resolver.lock.len() || old.len) && old != text.str_view()) file::save(lock, (char[])text.str_view())!!;
	return package;
}

<*
 `text` as a string of the language, with its `"` and `\` escaped.
*>
fn String quoted(String text) => string::tformat("\"%s\"", text.treplace("\\", "\\\\").treplace("\"", "\\\""));

fn HashMap{String, Locked} read_lock(String file, Options* options)
{
	HashMap{String, Locked} entries;
	entries.tinit();
	if (!file::is_file(file)) return entries;
	Parser* parser = project_parser(file, options);
	while (try token = parser.next())
	{
		if (token.text != "locked") project_error(token, PROJECT_BLOCK, string::tformat("`%s` is not a block of `%s`", token.text, LOCK_FILE), string::tformat("thrust writes `%s`: remove it and build again", LOCK_FILE));
		Token* name = project_value(parser, token, WORD, "a name, the name of the dependency");
		expect_as(parser, token, name);
		Locked entry = { .name = name.text };
		while (Token* word = block_word(parser, token))
		{
			String value = project_value(parser, word, STR, "a string").str;
			switch (word.text)
			{
				case "git":    entry.url = value;
				case "commit": entry.commit = value;
				case "revision":
					entry.kind = "commit";
					entry.revision = value;
				case "tag":
				case "branch":
					entry.kind = word.text;
					entry.revision = value;
				default: project_error(word, PROJECT_SETTING, string::tformat("`%s` is not a setting of `%s`", word.text, LOCK_FILE), string::tformat("thrust writes `%s`: remove it and build again", LOCK_FILE));
			}
		}
		entries.set(entry.name, entry);
	}
	return entries;
}

fn void Project.add_dependencies(&self, Package* package, Resolver* resolver)
{
	foreach (&block : self.dependencies)
	{
		String directory = block.git ? resolver.fetch(block) : canonical_path(self.path(block.path.str));
		if (!directory.len) continue;
		if (try first = resolver.sources.get(block.name.text))
		{
			if (first.directory != directory)
			{
				report(block.path ?: block.git, PROJECT_DEPENDENCY, "the dependency `%s` comes from two sources", block.name.text);
				note(first.place.loc, "declared here with another one");
				help("the dependencies named `%s` in the project and in its dependencies must be the same project: give them one source, or other names", block.name.text);
				abort_compilation();
			}
		}
		else
		{
			resolver.sources.set(block.name.text, { block.path ?: block.git, directory });
		}
		if (resolver.loading.contains(directory))
		{
			report(block.name, PROJECT_DEPENDENCY, "the dependency `%s` depends on the project that uses it", block.name.text);
			help("two projects cannot use each other: move what they share to a third one");
			abort_compilation();
		}
		Package* found = resolver.known.get(directory) ?? null;
		if (!found)
		{
			found = load_dependency(block, directory, resolver);
			resolver.known.set(directory, found);
		}
		if (block.version) check_version(block, found.version);
		package.dependencies.push({ block.name.text, found });
	}
}

<*
 The directory of the clone of a git dependency, checked out at the commit of `lock.phrt`, or at the
 one its tag, branch or commit names when the lock has none for it.
*>
fn String Resolver.fetch(&self, DependencyBlock* block)
{
	String name = block.name.text;
	String directory = string::tformat("%s/build/deps/%s", self.root, name);
	if (try first = self.fetched.get(name))
	{
		if (first.git.str == block.git.str && (first.kind ? first.kind.text : "") == (block.kind ? block.kind.text : "") && (first.revision ? first.revision.str : "") == (block.revision ? block.revision.str : "")) return directory;
		report(block.git, PROJECT_DEPENDENCY, "the git dependency `%s` comes from two sources", name);
		note(first.git.loc, "declared here with another one");
		help("the git dependencies of a project and of its dependencies are cloned in `build/deps/<name>`: give them the same url and revision, or other names");
		abort_compilation();
	}
	self.fetched.set(name, block);
	if (self.offline)
	{
		if (file::exists(string::tformat("%s/.git", directory))) return directory;
		// Without a code: only the editor shows it, the builds clone the dependency.
		emit(WARNING, block.git.loc, "", "the git dependency `%s` is not cloned yet", name);
		help("run `thrust fetch` to clone it, the editor does not use the network");
		return "";
	}
	if (catch find_in_path("git")) project_error(block.git, PROJECT_DEPENDENCY, string::tformat("the git dependency `%s` needs the `git` command", name), "install git, or use a `path` dependency");
	Locked? locked = self.locked.get(name);
	bool keep = @ok(locked) && self.update != "*" && self.update != name && locked!!.matches(block);
	String commit;
	if (keep)
	{
		commit = locked!!.commit;
		if (head_commit(directory) != commit) self.clone(block, directory, commit, true);
	}
	else
	{
		String revision = "HEAD";
		if (block.kind) revision = block.kind.text == "tag" ? string::tformat("refs/tags/%s", block.revision.str) : block.kind.text == "branch" ? string::tformat("refs/remotes/origin/%s", block.revision.str) : block.revision.str;
		commit = self.clone(block, directory, revision, false);
	}
	Locked entry = { .name = name, .url = block.git.str, .commit = commit };
	if (block.kind)
	{
		entry.kind = block.kind.text;
		entry.revision = block.revision.str;
	}
	self.lock.push(entry);
	return directory;
}

fn String Resolver.clone(&self, DependencyBlock* block, String directory, String revision, bool locked)
{
	if (!self.options.silent) io::printfn("[INFO] Fetching %s from %s", block.name.text, block.git.str);
	if (file::is_dir(directory)) path::rmtree(path::tnew(directory)!!)!!;
	path::mkdir(directory.path_tdirname()!!, true)!!;
	if (!git({ "clone", "-q", block.git.str, directory })) project_error(block.git, PROJECT_DEPENDENCY, string::tformat("cannot clone `%s`", block.git.str), "check the url and that the repository can be reached: git says why above");
	if (git({ "-C", directory, "checkout", "-q", "--detach", revision })) return head_commit(directory);
	if (locked) project_error(block.git, PROJECT_DEPENDENCY, string::tformat("`%s` has no commit `%s`, the one of `%s`", block.git.str, revision, LOCK_FILE), string::tformat("run `thrust update %s` to take the one of its %s again", block.name.text, block.kind ? block.kind.text : "default branch"));
	project_error(block.revision, PROJECT_DEPENDENCY, string::tformat("`%s` has no %s `%s`", block.git.str, block.kind.text, block.revision.str), string::tformat("give a %s of the repository", block.kind.text));
}

fn bool git(String[] args)
{
	List{String} command;
	command.tinit();
	command.push("git");
	command.push_all(args);
	return (process::run(command.array_view(), SpawnOptions.INHERIT_ENV, out: process::INHERIT, err: process::INHERIT) ?? 1) == 0;
}

<*
 The commit a clone is checked out at, empty when `directory` is not one.
*>
fn String head_commit(String directory)
{
	if (!file::exists(string::tformat("%s/.git", directory))) return "";
	char[] buffer = mem::talloc_array(char, 128);
	String? out = process::run_capture_stdout(buffer, { "git", "-C", directory, "rev-parse", "HEAD" }, SpawnOptions.INHERIT_ENV);
	return (out ?? "").trim().tcopy();
}

fn Package* load_dependency(DependencyBlock* block, String directory, Resolver* resolver)
{
	Token* source = block.git ?: block.path;
	String file = string::tformat("%s/%s", directory, PROJECT_FILE);
	if (!file::is_file(file)) project_error(source, PROJECT_DEPENDENCY, string::tformat("the dependency `%s` has no `%s` in `%s`", block.name.text, PROJECT_FILE, source.str), "give the directory of a project, which `thrust new lib <name>` creates");
	Project project = read_project(file, resolver.options);
	List{String} libraries;
	libraries.tinit();
	foreach (&build : project.builds) if (build.kind != "executable") libraries.push(build.name.text);
	if (libraries.len() != 1)
	{
		report(block.name, PROJECT_DEPENDENCY, "the dependency `%s` has %s", block.name.text, libraries.len() ? string::tformat("several libraries: %s", quoted_list(libraries.array_view())) : "no library");
		help("a dependency is a project with one `static_library` or `shared_library`, whose files `addin \"%s/<file>\"` reaches", block.name.text);
		abort_compilation();
	}
	Build* build = project.find(libraries[0]);
	Package* package = mem::tnew(Package, { .is_dependency = true, .root = project.main(build), .version = project.version });
	List{String} paths;
	paths.tinit();
	foreach (part : (Build*[2]){ &project.common, build }) foreach (include : part.includes) paths.push(project.path(include));
	paths.push(package.root.path_tdirname()!!);
	foreach (part : (Build*[2]){ &project.common, build }) package.links.push_all(part.links.array_view());
	paths.push_all(resolver.library);
	package.search_paths = paths.array_view();
	resolver.loading.push(directory);
	project.add_dependencies(package, resolver);
	(void)resolver.loading.pop();
	return package;
}

<*
 The `link_arg` of the dependencies of `self` and of theirs, each package once.
*>
fn void Package.add_links(&self, List{Token*}* links, List{Package*}* seen)
{
	foreach (dependency : self.dependencies)
	{
		if (seen.contains(dependency.package)) continue;
		seen.push(dependency.package);
		links.push_all(dependency.package.links.array_view());
		dependency.package.add_links(links, seen);
	}
}

<*
 The library that a `link_arg` names and its version, empty when it names none: `-l:libssl.so.3`, a path to
 `libssl.so.3`, or `-lssl` whose version is the `-L` of its project.
*>
fn String link_library(Token* link, Token*[] links, String* version)
{
	String arg = link.str;
	*version = "";
	if (arg.starts_with("-l") && !arg.starts_with("-l:"))
	{
		DString directories;
		directories.tinit();
		foreach (other : links) if (other.loc.file == link.loc.file && other.str.starts_with("-L")) directories.appendf("%s ", other.str);
		*version = directories.str_view();
		return string::tformat("lib%s", arg[2..]);
	}
	String name = arg.starts_with("-l:") ? arg[3..] : (arg.file_tbasename() ?? arg);
	if (!name.starts_with("lib")) return "";
	sz? shared = name.index_of(".so");
	if (catch shared) return name.ends_with(".a") ? name[:name.len - 2] : "";
	if (name.len > shared + 4) *version = name[shared + 4..];
	return name[:shared];
}

<*
 Two arguments that link two versions of one library: other numbers after `.so`, or `-l` with other `-L`.
*>
fn void check_links(Token*[] links)
{
	foreach (i, link : links)
	{
		String version;
		String library = link_library(link, links, &version);
		if (!library.len || !version.len) continue;
		foreach (other : links[i + 1..])
		{
			String other_version;
			if (link_library(other, links, &other_version) != library || !other_version.len || other_version == version) continue;
			// `-l` names its version by its directories.
			String first = version.starts_with("-L") ? string::tformat("%s` from `%s", link.str, version.trim()) : link.str;
			String second = other_version.starts_with("-L") ? string::tformat("%s` from `%s", other.str, other_version.trim()) : other.str;
			report(other, PROJECT_DEPENDENCY, "the library `%s` is linked in two versions: `%s` and `%s`", library, first, second);
			note(link.loc, "the other one is asked here");
			help("make the projects and their dependencies agree on one version of `%s`", library);
			abort_compilation();
		}
	}
}

<*
 The numbers of a version such as `1.2.3`, padded with zeros: how many are given, or 0 when it is not one.
*>
fn int version_parts(String text, int[3]* parts)
{
	// shortcut: a pre-release or build suffix (`-beta`, `+git`) is not a version here; read them if projects use them.
	String[] words = text.tsplit(".");
	if (words.len > 3) return 0;
	*parts = {};
	foreach (i, word : words)
	{
		if (!word.len || word.len > 9) return 0;
		foreach (c : word) if (!c.is_digit()) return 0;
		(*parts)[i] = word.to_int()!!;
	}
	return (int)words.len;
}

<*
 The versions that `text` accepts, from `lower` included to `upper` excluded (all zeros for no bound), as cargo
 reads `>=1.2`, `=1.2.3`, `^1.2`, `~1.2`, and `1.2` for `^1.2`. False when it is not a requirement.
*>
fn bool version_range(String text, int[3]* lower, int[3]* upper)
{
	String op = "^";
	foreach (prefix : (String[4]){ ">=", "=", "^", "~" })
	{
		if (text.starts_with(prefix))
		{
			op = prefix;
			text = text[prefix.len..];
			break;
		}
	}
	int count = version_parts(text, lower);
	if (!count) return false;
	*upper = {};
	if (op == ">=") return true;
	// The number raised for the bound: the first non-zero one for `^`, the minor for `~`, the last given for `=`.
	int bump = count - 1;
	if (op == "~") bump = count > 1 ? 1 : 0;
	if (op == "^")
	{
		for (int i = 0; i < count; i++)
		{
			if ((*lower)[i])
			{
				bump = i;
				break;
			}
		}
	}
	*upper = *lower;
	(*upper)[bump]++;
	for (int i = bump + 1; i < 3; i++) (*upper)[i] = 0;
	return true;
}

fn int compare_versions(int[3] a, int[3] b)
{
	for (int i = 0; i < 3; i++) if (a[i] != b[i]) return a[i] < b[i] ? -1 : 1;
	return 0;
}

<*
 Whether `version` is one that `requirement` accepts.
*>
fn bool version_matches(String requirement, String version)
{
	int[3] lower, upper, parts;
	if (!version_range(requirement, &lower, &upper) || !version_parts(version, &parts)) return false;
	return compare_versions(parts, lower) >= 0 && (compare_versions(upper, {}) == 0 || compare_versions(parts, upper) < 0);
}

<*
 The error when the project of a dependency has no version that its `version` accepts.
*>
fn void check_version(DependencyBlock* block, String version)
{
	if (version_matches(block.version.str, version)) return;
	if (!version.len)
	{
		report(block.version, PROJECT_DEPENDENCY, "the project of the dependency `%s` has no version, `%s` is asked", block.name.text, block.version.str);
		help("give it one with `version \"<version>\"` in its `project` block, or remove the requirement");
	}
	else
	{
		report(block.version, PROJECT_DEPENDENCY, "the project of the dependency `%s` has the version `%s`, `%s` is asked", block.name.text, version, block.version.str);
		help("use a version of the dependency that `%s` accepts, or change the requirement", block.version.str);
	}
	abort_compilation();
}
