module thrust;
import std::io, std::io::file, std::io::path, std::os::env, std::os::process, std::collections;

const String PROJECT_FILE = "project.thrt";

<*
 A target of `project.thrt`: what one root file builds, and how. The `project` block has the same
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
	List{String} defines;
	List{String} includes;
	List{String} links;
}

<*
 `dependency <name> path "<directory>" end`: another project, whose library the files of this one reach
 with `addin "<name>/<file>"`.
*>
struct DependencyBlock
{
	Token* name;
	Token* path;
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
	String[]         search_paths;  // Its `include`, the directory of its root file, the standard library.
	List{Dependency} dependencies;  // Its own only: those of a dependency are not seen by the project.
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
const String[] PROJECT_SETTINGS = { "version", "main", "entry", "optimize", "unsafe_arrays", "define", "include", "link", "platform", "output" };

<*
 The `project.thrt` of the current directory or of the closest directory above it.
*>
fn String? find_project()
{
	Path? start = path::tcwd();
	if (catch start) return NOT_FOUND~;
	String directory = (String)start;
	while (true)
	{
		String candidate = string::tformat("%s/%s", directory, PROJECT_FILE);
		if (file::is_file(candidate)) return candidate;
		if (directory == "/" || !directory.len) return NOT_FOUND~;
		directory = directory.path_tdirname() ?? "/";
	}
}

<*
 Reads `project.thrt` with the lexer and the preprocessor of the language, for the host.
*>
fn Project read_project(String file, Options* options)
{
	Parser* parser = new_parser(file, options, find_target(host_target_name()));
	parser.push_file(file, read_source(file));
	recovery = null;
	Project project = { .root = file.path_tdirname()!!, .file = file };
	while (try token = parser.next()) project.block(parser, token);
	if (!project.builds.len())
	{
		report_at({ file, 1, 1, 0 }, PROJECT_TARGET, "the project has no target");
		help("add one, for example `executable demo main \"src/main.thrt\" end`");
		abort_compilation();
	}
	return project;
}

fn void Project.block(&self, Parser* parser, Token* token)
{
	switch (token.text)
	{
		case "project":
			if (self.name.len) project_error(token, PROJECT_TARGET, "the project already has a `project` block", "write the name and the common settings of the project in one block");
			self.name = project_value(parser, token, STR, "a string, the name of the project").str;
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
	while (true)
	{
		Token*? next = parser.next();
		if (catch next)
		{
			report(keyword, UNCLOSED_BLOCK, "the `dependency` block is never closed");
			help("close it with `end`, every block ends with one");
			abort_compilation();
		}
		Token* word = next;
		if (word.kind == KEYWORD && word.keyword == END) break;
		if (word.text != "path")
		{
			report(word, PROJECT_SETTING, "`%s` is not a setting of a dependency", word.text);
			help("a dependency is found with `path \"<directory>\"`, the directory of its project");
			abort_compilation();
		}
		block.path = project_value(parser, word, STR, "a string, the directory of the project of the dependency");
	}
	if (!block.path) project_error(name, PROJECT_DEPENDENCY, string::tformat("the dependency `%s` has no `path`", name.text), "give the directory of its project, for example `path \"../shapes\"`");
	self.dependencies.push(block);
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
	while (true)
	{
		Token*? next = parser.next();
		if (catch next)
		{
			report(opener, UNCLOSED_BLOCK, "the `%s` block is never closed", opener.text);
			help("close it with `end`, every block ends with one");
			abort_compilation();
		}
		Token* word = next;
		if (word.kind == KEYWORD && word.keyword == END) return;
		switch (word.text)
		{
			case "version":
				if (!common) project_error(word, PROJECT_SETTING, "`version` belongs to the `project` block", "move it to `project \"<name>\" … end`");
				self.version = project_value(parser, word, STR, "a string, such as \"0.1.0\"").str;
			case "main":     build.main = project_value(parser, word, STR, "a string, the path of the root file").str;
			case "entry":    build.entry = project_value(parser, word, WORD, "a name, the entry function").text;
			case "include":  build.includes.push(project_value(parser, word, STR, "a string, a directory for `addin`").str);
			case "link":     build.links.push(project_value(parser, word, STR, "a string, an argument of the linker").str);
			case "output":   build.output = project_value(parser, word, STR, "a string, the name of the output").str;
			case "unsafe_arrays": build.unsafe_arrays = true;
			case "define":
				Token* name = project_value(parser, word, WORD, "a name, for `#ifdef`");
				build.defines.push(name.text);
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
				help("the settings are `main`, `entry`, `optimize`, `unsafe_arrays`, `define`, `include`, `link`, `platform` and `output`%s", common ? ", and `version` for the project" : "");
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
fn Options Project.options(&self, Build* build, Options* global, String[] library, bool release)
{
	Options options = *global;
	options.include_paths = {};
	options.defines = {};
	options.link_args = {};
	options.include_paths.tinit();
	options.defines.tinit();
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
		foreach (include : part.includes) options.include_paths.push(self.path(include));
		options.defines.push_all(part.defines.array_view());
		options.link_args.push_all(part.links.array_view());
	}
	// The directory of the root file, then the standard library.
	options.include_paths.push(self.main(build).path_tdirname()!!);
	options.include_paths.push_all(library);
	options.package = self.package(global, library);
	String profile = release ? "release" : "debug";
	String directory = string::tformat("%s/build/%s", self.root, profile);
	(void)path::mkdir(directory, true);
	String output = build.output.len ? build.output : self.common.output.len ? self.common.output : build.name.text;
	options.output = string::tformat("%s/%s", directory, output);
	return options;
}

fn String Project.main(&self, Build* build) => self.path(build.main.len ? build.main : self.common.main);

fn int Project.compile(&self, Build* build, Options* global, String[] library, bool release, String[] program_args)
{
	Options options = self.options(build, global, library, release);
	String main = self.main(build);
	if (!file::is_file(main)) die("the root file `%s` of the target `%s` does not exist", main, build.name.text);
	if (!options.silent) io::printfn("[INFO] Building %s (%s)", build.name.text, release ? "release" : "debug");
	return compile(&options, main, program_args);
}

<*
 `thrust build [--release] [-s] [target]`, `thrust run [--release] [-s] [target] [-- args]` and
 `thrust clean [-s]`, for the project of the current directory.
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
				if (arg.starts_with("-") || name.len || command == "clean") usage_error(string::tformat("unknown argument `%s` for `%s`", arg, command));
				name = arg;
		}
	}
	String? file = find_project();
	if (catch file) die("no `%s` in this directory or above it: `thrust %s` builds a project", PROJECT_FILE, command);
	Project project = read_project(file, options);
	switch (command)
	{
		case "clean":
			String directory = project.path("build");
			if (!file::is_dir(directory)) return 0;
			if (!options.silent) io::printfn("[INFO] Removing %s", directory);
			path::rmtree(path::tnew(directory)!!)!!;
			return 0;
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
	file::save(string::tformat("%s/%s", directory, PROJECT_FILE), (char[])string::tformat("project \"%s\" version \"0.1.0\" end\n\n%s %s\n  main \"%s\"\nend\n", name, kind, name, source))!!;
	String code = library
		? string::tformat("// The library %s: its names are in its namespace, such as `%s::add`.\nnamespace %s\n  fn add int a int b -> int as a b + end\nend\n", name, name, name)
		: string::tformat("// The program %s: `thrust run` builds it and runs `main`.\nfn main -> int as\n  0\nend\n", name);
	String file = string::tformat("%s/%s", directory, source);
	if (!file::exists(file)) file::save(file, (char[])code)!!;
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

<*
 The package of the project: its dependencies, and theirs, read once each.
*>
fn Package* Project.package(&self, Options* options, String[] library)
{
	Package* package = mem::tnew(Package);
	List{String} loading;
	loading.tinit();
	loading.push(canonical_path(self.root));
	HashMap{String, Package*} known;
	known.tinit();
	self.add_dependencies(package, options, library, &loading, &known);
	return package;
}

fn void Project.add_dependencies(&self, Package* package, Options* options, String[] library, List{String}* loading, HashMap{String, Package*}* known)
{
	foreach (&block : self.dependencies)
	{
		String directory = canonical_path(self.path(block.path.str));
		if (loading.contains(directory))
		{
			report(block.name, PROJECT_DEPENDENCY, "the dependency `%s` depends on the project that uses it", block.name.text);
			help("two projects cannot use each other: move what they share to a third one");
			abort_compilation();
		}
		Package* found = known.get(directory) ?? null;
		if (!found)
		{
			found = load_dependency(block, directory, options, library, loading, known);
			known.set(directory, found);
		}
		package.dependencies.push({ block.name.text, found });
	}
}

fn Package* load_dependency(DependencyBlock* block, String directory, Options* options, String[] library, List{String}* loading, HashMap{String, Package*}* known)
{
	String file = string::tformat("%s/%s", directory, PROJECT_FILE);
	if (!file::is_file(file)) project_error(block.path, PROJECT_DEPENDENCY, string::tformat("the dependency `%s` has no `%s` in `%s`", block.name.text, PROJECT_FILE, block.path.str), "give the directory of a project, which `thrust new lib <name>` creates");
	Project project = read_project(file, options);
	// Reading it forgot the text of the project that uses it, which its errors quote.
	sources.set(block.name.loc.file, read_source(block.name.loc.file));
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
	Package* package = mem::tnew(Package, { .is_dependency = true, .root = project.main(build) });
	List{String} paths;
	paths.tinit();
	foreach (part : (Build*[2]){ &project.common, build }) foreach (include : part.includes) paths.push(project.path(include));
	paths.push(package.root.path_tdirname()!!);
	paths.push_all(library);
	package.search_paths = paths.array_view();
	loading.push(directory);
	project.add_dependencies(package, options, library, loading, known);
	(void)loading.pop();
	return package;
}
