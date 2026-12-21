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

fn Run thrust(String[] args, String directory = "", String[] extra = {})
{
	DString line;
	line.tinit();
	foreach (i, arg : args) line.appendf(i ? "\n%s" : "%s", arg);
	// The environment is replaced: `c3c` is found through PATH.
	List{String} environment;
	environment.tinit();
	environment.push_all({ string::tformat("%s=%s", COMMAND_VARIABLE, line.str_view()), string::tformat("PATH=%s", env::tget_var("PATH") ?? ""), string::tformat("%s=%s", DIRECTORY_VARIABLE, directory.len ? directory : ".") });
	environment.push_all(extra);
	return execute({ SELF }, environment.array_view());
}

// More than a pipe holds, on both outputs: the test harness reads them whole.
fn void long_outputs_are_read_whole() @test
{
	Run run = execute({ "sh", "-c", "yes | head -c 200000; yes | head -c 100000 >&2" });
	test::eq(run.code, 0);
	test::eq(run.out.len, 200000);
	test::eq(run.err.len, 100000);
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
	test::@check(run.err.contains("no `project.phrt` in this directory or above it"), "%s", run.err);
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
		String repository = (String)path::tcwd()!!;
		String err = run.err.treplace(root, "$ROOT").treplace(repository, "$REPO").treplace(env::tget_var("HOME") ?? "$HOME", "$HOME");
		expect_err({ .err = err }, string::tformat("%s/%s.err", errors, name));
	}
}

fn String fresh_directory(String directory)
{
	if (file::is_dir(directory)) path::rmtree(path::tnew(directory)!!)!!;
	path::mkdir(directory, true)!!;
	return directory;
}

fn void new_and_init_create_projects_that_build() @test
{
	String root = fresh_directory(string::tformat("%s/created", build_dir()));
	test::eq(thrust({ "new", "--no-git", "-s", "hello" }, root).code, 0);
	String hello = string::tformat("%s/hello", root);
	test::eq(read_text(string::tformat("%s/project.phrt", hello)), "project \"hello\" as version \"0.1.0\" end\n\nexecutable hello as\n  main \"src/main.thrt\"\nend\n");
	test::eq(read_text(string::tformat("%s/.gitignore", hello)), "build/\n");
	Run run = thrust({ "run", "-s" }, hello);
	test::eq(run.code, 0);
	test::eq(run.out, "Hello, world!\n");
	test::eq(thrust({ "new", "lib", "--no-git", "-s", "geo" }, root).code, 0);
	String geo = string::tformat("%s/geo", root);
	test::@check(read_text(string::tformat("%s/project.phrt", geo)).contains("static_library geo as\n  main \"src/geo.thrt\""), "library");
	test::eq(thrust({ "build", "-s" }, geo).code, 0);
	test::@check(file::is_file(string::tformat("%s/build/debug/geo.a", geo)), "geo.a");
	Run tested = thrust({ "test", "-s" }, geo);
	test::eq(tested.code, 0);
	test::@check(tested.out.contains("1 passed, 0 failed"), "%s", tested.out);
	// `init` names the project after its directory; inside the repository of the compiler, git is not started.
	String app = string::tformat("%s/my_app", root);
	path::mkdir(app)!!;
	test::eq(thrust({ "init", "-s" }, app).code, 0);
	test::@check(read_text(string::tformat("%s/project.phrt", app)).contains("executable my_app"), "init");
	test::@check(!file::exists(string::tformat("%s/.git", app)), "no nested repository");
	test::@check(thrust({ "init" }, app).err.contains("already has a `project.phrt`"), "init twice");
	test::@check(thrust({ "new", "hello" }, root).err.contains("`hello` already exists"), "new twice");
	test::@check(thrust({ "new", "9lives" }, root).err.contains("`9lives` is not a name of thrust"), "name");
	test::@check(thrust({ "new" }, root).err.contains("`new` takes the name of the project"), "no name");
}

fn void new_starts_a_git_repository() @test
{
	if (catch find_in_path("git")) return;
	// Outside of the repository of the compiler.
	String root = fresh_directory("/tmp/thrust_new_git");
	test::eq(thrust({ "new", "-s", "tracked" }, root).code, 0);
	test::@check(file::is_dir(string::tformat("%s/tracked/.git", root)), "git init");
	path::rmtree(path::tnew(root)!!)!!;
}

fn void projects_use_the_libraries_of_their_dependencies() @test
{
	// `uses` reaches `shapes`, which reaches `math`, its own dependency, and a directory of its `include`.
	Run run = thrust({ "run", "-s" }, string::tformat("%s/uses", PROJECTS));
	test::eq(run.err, "");
	test::eq(run.out, "24\n36\n");
	// The `link_arg` of the libraries of the dependencies, and of theirs, are given once each.
	String built = thrust({ "build" }, string::tformat("%s/uses", PROJECTS)).out;
	test::eq(built.tsplit("-z --as-needed").len, 2);
	test::@check(built.contains("-z -L/usr/lib"), "%s", built);
	test::eq(thrust({ "clean", "-s" }, string::tformat("%s/uses", PROJECTS)).code, 0);
}

fn void commit_all(String repository, String message)
{
	test::eq(execute({ "git", "-C", repository, "-c", "user.name=thrust", "-c", "user.email=thrust@localhost", "commit", "-q", "-a", "-m", message }).code, 0);
}

fn void git_dependencies_are_cloned_at_the_commits_of_the_lock() @test
{
	if (catch find_in_path("git")) return;
	String root = (String)path::tnew(fresh_directory(string::tformat("%s/git_dependencies", build_dir())))!!.absolute(tmem)!!;
	String math = string::tformat("%s/math", root);
	test::eq(execute({ "cp", "-r", string::tformat("%s/math", PROJECTS), math }).code, 0);
	String source = string::tformat("%s/src/math.thrt", math);
	test::eq(execute({ "git", "init", "-q", math }).code, 0);
	test::eq(execute({ "git", "-C", math, "add", "-A" }).code, 0);
	commit_all(math, "three");
	test::eq(execute({ "git", "-C", math, "tag", "v1" }).code, 0);
	file::save(source, (char[])"namespace math fn three -> int as 4 end end\n")!!;
	commit_all(math, "four");
	String app = string::tformat("%s/app", root);
	path::mkdir(string::tformat("%s/src", app), true)!!;
	file::save(string::tformat("%s/src/main.thrt", app), (char[])"addin \"std/io\" use std addin \"math\"\nfn main -> int as math::three :println 0 end\n")!!;
	String url = string::tformat("file://%s", math);
	String project = string::tformat("%s/project.phrt", app);
	String header = string::tformat("project \"app\" as addin \"%s/test/programs/lib\" end\nexecutable app as main \"src/main.thrt\" end\n", (String)path::tcwd()!!);
	file::save(project, (char[])string::tformat("%sdependency math as git \"%s\" tag \"v1\" end\n", header, url))!!;
	Run run = thrust({ "run", "-s" }, app);
	test::eq(run.err, "");
	test::eq(run.out, "3\n");
	String lock = string::tformat("%s/lock.phrt", app);
	test::@check(read_text(lock).contains(string::tformat("locked math as\n  git \"%s\"\n  tag \"v1\"\n  commit \"", url)), "%s", read_text(lock));
	// Another revision in the project: the lock follows it.
	file::save(project, (char[])string::tformat("%sdependency math as git \"%s\" end\n", header, url))!!;
	test::eq(thrust({ "run", "-s" }, app).out, "4\n");
	// A new commit is not taken, even without the repository, until `thrust update`.
	file::save(source, (char[])"namespace math fn three -> int as 5 end end\n")!!;
	commit_all(math, "five");
	String moved = string::tformat("%s/moved", root);
	test::eq(execute({ "mv", math, moved }).code, 0);
	test::eq(thrust({ "run", "-s" }, app).out, "4\n");
	test::eq(execute({ "mv", moved, math }).code, 0);
	test::@check(thrust({ "update", "-s", "nope" }, app).err.contains("the project has no git dependency `nope`"), "update nope");
	test::eq(thrust({ "update", "-s", "math" }, app).code, 0);
	test::eq(thrust({ "run", "-s" }, app).out, "5\n");
	// A commit, then no revision again: the default branch is taken again, without `update`.
	String first = execute({ "git", "-C", math, "rev-parse", "--short=8", "v1" }).out.trim();
	file::save(project, (char[])string::tformat("%sdependency math as git \"%s\" commit \"%s\" end\n", header, url, first))!!;
	test::eq(thrust({ "run", "-s" }, app).out, "3\n");
	test::@check(read_text(lock).contains(string::tformat("  revision \"%s\"\n  commit \"", first)), "%s", read_text(lock));
	file::save(project, (char[])string::tformat("%sdependency math as git \"%s\" end\n", header, url))!!;
	test::eq(thrust({ "run", "-s" }, app).out, "5\n");
	// The strings of the lock are escaped: an url with a `"` is read back.
	String quote = string::tformat("%s/ma\"th", root);
	test::eq(execute({ "cp", "-r", math, quote }).code, 0);
	file::save(project, (char[])string::tformat("%sdependency math as git \"file://%s/ma\\\"th\" end\n", header, root))!!;
	test::eq(thrust({ "run", "-s" }, app).out, "5\n");
	test::@check(read_text(lock).contains("ma\\\"th\""), "%s", read_text(lock));
	test::eq(thrust({ "run", "-s" }, app).out, "5\n");
	file::save(project, (char[])string::tformat("%sdependency math as git \"%s\" end\n", header, url))!!;
	test::eq(thrust({ "run", "-s" }, app).out, "5\n");
	// After `clean`, the clone comes back at the commit of the lock: `fetch` clones without building.
	String locked = read_text(lock);
	test::eq(thrust({ "clean", "-s" }, app).code, 0);
	test::eq(thrust({ "fetch", "-s" }, app).code, 0);
	test::@check(file::is_dir(string::tformat("%s/build/deps/math/.git", app)) && !file::is_dir(string::tformat("%s/build/debug", app)), "fetch");
	test::eq(thrust({ "run", "-s" }, app).out, "5\n");
	test::eq(read_text(lock), locked);
	// A commit of the lock that the repository does not have.
	file::save(lock, (char[])locked.treplace(locked[locked.index_of("commit \"")!! + 8:40], "0123456789012345678901234567890123456789"))!!;
	test::@check(thrust({ "build", "-s" }, app).err.contains("run `thrust update math`"), "lost commit");
	file::save(lock, (char[])locked)!!;
	file::save(project, (char[])string::tformat("%sdependency math as git \"%s\" tag \"v9\" end\n", header, url))!!;
	test::@check(thrust({ "build", "-s" }, app).err.contains("has no tag `v9`"), "unknown tag");
	file::save(project, (char[])string::tformat("%sdependency math as git \"file://%s/nowhere\" end\n", header, root))!!;
	test::@check(thrust({ "build", "-s" }, app).err.contains("cannot clone"), "bad url");
	// The git dependencies of a dependency are cloned with those of the project: one source per name.
	String shapes = string::tformat("%s/shapes", root);
	path::mkdir(string::tformat("%s/src", shapes), true)!!;
	file::save(string::tformat("%s/src/shapes.thrt", shapes), (char[])"addin \"math\"\nnamespace shapes fn three -> int as math::three end end\n")!!;
	file::save(string::tformat("%s/project.phrt", shapes), (char[])string::tformat("static_library shapes as main \"src/shapes.thrt\" end\ndependency math as git \"%s\" tag \"v1\" end\n", url))!!;
	file::save(project, (char[])string::tformat("%sdependency math as git \"%s\" end\ndependency shapes as path \"../shapes\" end\n", header, url))!!;
	Run twice = thrust({ "build", "-s" }, app);
	test::@check(twice.err.contains("the git dependency `math` comes from two sources"), "%s", twice.err);
	file::save(project, (char[])string::tformat("%sdependency shapes as path \"../shapes\" end\n", header))!!;
	file::save(string::tformat("%s/src/main.thrt", app), (char[])"addin \"std/io\" use std addin \"shapes\"\nfn main -> int as shapes::three :println 0 end\n")!!;
	test::eq(thrust({ "run", "-s" }, app).out, "3\n");
	test::@check(file::is_dir(string::tformat("%s/build/deps/math", app)), "cloned in the project");
}

fn void ssh_urls_are_told_apart() @test
{
	foreach (String url : { "ssh://git@github.com/a/b.git", "git+ssh://host/b", "git@github.com:a/b.git", "host:b" }) test::@check(is_ssh_url(url), "%s is ssh", url);
	foreach (String url : { "https://github.com/a/b.git", "file:///tmp/b", "/tmp/b", "../b", "./a:b", "b" }) test::@check(!is_ssh_url(url), "%s is not ssh", url);
}

<*
 A dependency over ssh warns, and is cloned: ssh is a script that runs the command of git here.
*>
fn void ssh_dependencies_warn_and_are_cloned() @test
{
	if (catch find_in_path("git")) return;
	String root = (String)path::tnew(fresh_directory(string::tformat("%s/ssh_dependency", build_dir())))!!.absolute(tmem)!!;
	String ssh = string::tformat("%s/ssh", root);
	file::save(ssh, (char[])"#!/bin/sh\nfor last; do :; done\nexec sh -c \"$last\"\n")!!;
	test::eq(execute({ "chmod", "+x", ssh }).code, 0);
	String math = string::tformat("%s/math", root);
	test::eq(execute({ "cp", "-r", string::tformat("%s/math", PROJECTS), math }).code, 0);
	test::eq(execute({ "git", "init", "-q", math }).code, 0);
	test::eq(execute({ "git", "-C", math, "add", "-A" }).code, 0);
	commit_all(math, "three");
	String app = string::tformat("%s/app", root);
	path::mkdir(string::tformat("%s/src", app), true)!!;
	file::save(string::tformat("%s/src/main.thrt", app), (char[])"addin \"std/io\" use std addin \"math\"\nfn main -> int as math::three :println 0 end\n")!!;
	String header = string::tformat("project \"app\" as addin \"%s/test/programs/lib\" end\nexecutable app as main \"src/main.thrt\" end\n", (String)path::tcwd()!!);
	file::save(string::tformat("%s/project.phrt", app), (char[])string::tformat("%sdependency math as git \"ssh://here%s\" end\n", header, math))!!;
	Run run = thrust({ "run", "-s" }, app, { string::tformat("GIT_SSH_COMMAND=%s", ssh) });
	test::eq(run.out, "3\n");
	test::@check(run.err.contains("[WARNING W1101]") && run.err.contains("is cloned over ssh"), "%s", run.err);
}

fn void projects_run_their_tests() @test
{
	standard_library();
	String root = string::tformat("%s/tested", PROJECTS);
	String absolute = (String)path::tnew(root)!!.absolute(tmem)!!;
	Run run = thrust({ "test" }, root);
	test::eq(run.code, 1);
	test::eq(run.out.treplace(absolute, "$ROOT"),
		"test tests/main.thrt: main returns 0 ... ok\n"
		"test tests/numbers.thrt: double ... ok\n"
		"test tests/numbers.thrt: several asserts ... FAILED\n"
		"printed by a test that fails\n"
		"$ROOT/tests/numbers.thrt:10:3: assertion failed: wrong on purpose\n"
		"test tests/numbers.thrt: exit code ... FAILED\n"
		"exit code 7\n"
		"2 passed, 2 failed\n");
	// `-s` shows the failures only; a filter keeps the tests whose name contains it.
	test::eq(thrust({ "test", "-s", "exit" }, root).out, "test tests/numbers.thrt: exit code ... FAILED\nexit code 7\n0 passed, 1 failed\n");
	Run passing = thrust({ "test", "-s", "double" }, root);
	test::eq(passing.code, 0);
	test::eq(passing.out, "1 passed, 0 failed\n");
	test::eq(thrust({ "clean", "-s" }, root).code, 0);
	test::@check(thrust({ "test" }, string::tformat("%s/uses", PROJECTS)).err.contains("the project has no `tests` directory"), "no tests");
}

const String NETWORK_REPOSITORY = "github.com/PalsFreniers/thrustlibrepotest.git";

<*
 The copy of `test/libRepo` on GitHub, cloned over https, http and, when it is here, from the disk. Only with
 THRUST_NETWORK set: it needs the network. Not over ssh, which needs a key that GitHub knows (W1101).
*>
fn void git_dependencies_over_the_network() @test
{
	if (catch env::tget_var("THRUST_NETWORK")) return;
	if (catch find_in_path("git")) return;
	String root = (String)path::tnew(fresh_directory(string::tformat("%s/network", build_dir())))!!.absolute(tmem)!!;
	List{String} urls;
	urls.tinit();
	urls.push_all({ string::tformat("https://%s", NETWORK_REPOSITORY), string::tformat("http://%s", NETWORK_REPOSITORY) });
	if (file::is_dir("test/libRepo/.git")) urls.push(string::tformat("file://%s/test/libRepo", (String)path::tcwd()!!));
	foreach (i, url : urls)
	{
		String app = string::tformat("%s/app%d", root, i);
		path::mkdir(string::tformat("%s/src", app), true)!!;
		file::save(string::tformat("%s/src/main.thrt", app), (char[])"addin \"std/io\" use std addin \"librepo\"\nfn main -> int as librepo::answer :println 21 librepo::twice :println 0 end\n")!!;
		String header = string::tformat("project \"app\" as addin \"%s/test/programs/lib\" end\nexecutable app as main \"src/main.thrt\" end\n", (String)path::tcwd()!!);
		// The first commit, its tag, its branch, then the default branch.
		foreach (revision : (String[4]){ " commit \"4d362047\"", " tag \"v1\"", " branch \"matser\"", "" })
		{
			file::save(string::tformat("%s/project.phrt", app), (char[])string::tformat("%sdependency librepo as git \"%s\"%s end\n", header, url, revision))!!;
			Run run = thrust({ "run", "-s" }, app);
			test::@check(run.out == "42\n42\n", "%s%s:\n%s%s", url, revision, run.out, run.err);
		}
	}
}

fn void version_requirements_read_as_cargo() @test
{
	String[2][*] accepted = { { "1.2", "1.9.0" }, { "^1.2.3", "1.2.3" }, { "^0.2", "0.2.7" }, { "^0.0.3", "0.0.3" }, { "~1.2", "1.2.9" }, { "=1.2.3", "1.2.3" }, { "=1.2", "1.2.5" }, { ">=1.2", "7.0.0" }, { "1", "1.5" } };
	String[2][*] refused = { { "1.2", "2.0.0" }, { "1.2", "1.1.9" }, { "^0.2", "0.3.0" }, { "^0.0.3", "0.0.4" }, { "~1.2", "1.3.0" }, { "=1.2.3", "1.2.4" }, { ">=1.2", "1.1" }, { "1.2", "" }, { "1.2", "1.2.0-beta" }, { "1.x", "1.0.0" }, { "", "1.0.0" }, { "1.2.3.4", "1.2.3" } };
	foreach (pair : accepted) test::@check(version_matches(pair[0], pair[1]), "`%s` refuses %s", pair[0], pair[1]);
	foreach (pair : refused) test::@check(!version_matches(pair[0], pair[1]), "`%s` accepts %s", pair[0], pair[1]);
}
