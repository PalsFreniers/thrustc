module thrust;
import std::io, std::io::file, std::io::path, std::os, std::os::env, std::collections;

const String LSP = "test/lsp";
const String LSP_VARIABLE = "THRUST_LSP";

<*
 The test binary relaunches itself as a language server that reads the messages from
 the file named by LSP_VARIABLE, so that the parent compares what it answered.
*>
fn void lsp_child() @init
{
	String? input = env::tget_var(LSP_VARIABLE);
	if (catch input) return;
	Options options = default_options();
	File messages = file::open(input, "rb")!!;
	int code = serve(&options, &messages, io::stdout());
	(void)messages.close();
	os::exit(code);
}

<*
 Runs the session `test/lsp/<name>.in`, one message per line, where `$URI` is the uri of the
 directory of the project, and returns the bodies of the answers, one per line, where `$URI` and
 `$ROOT` stand for the uri and the path of the project.
*>
fn String run_session(String name, int code)
{
	String root = (String)path::tcwd()!!;
	String uri = file_uri(root);
	DString framed;
	framed.tinit();
	foreach (line : read_text(string::tformat("%s/%s.in", LSP, name)).tsplit("\n"))
	{
		if (!line.len) continue;
		String body = line.treplace("$URI", uri);
		framed.appendf("Content-Length: %d\r\n\r\n%s", body.len, body);
	}
	String input = string::tformat("%s/%s.lsp", build_dir(), name);
	file::save(input, (char[])framed.str_view())!!;
	Run run = execute({ SELF }, { string::tformat("%s=%s", LSP_VARIABLE, input) });
	// A crash also gives 1, so the sessions end with `shutdown` and must give 0.
	test::eq(run.code, code);
	DString bodies;
	bodies.tinit();
	foreach (i, part : run.out.tsplit("Content-Length: "))
	{
		if (!i) continue;
		String[] split = part.tsplit("\r\n\r\n", 2);
		test::eq(split.len, 2);
		bodies.appendf("%s\n", split[1].treplace(uri, "$URI").treplace(root, "$ROOT"));
	}
	return bodies.str_view();
}

<*
 Compares the answers of the session `name` with `test/lsp/<name>.out`.
*>
fn void expect_session(String name, int code)
{
	expect_err({ .err = run_session(name, code) }, string::tformat("%s/%s.out", LSP, name));
}

fn void lsp_publishes_the_diagnostics_of_each_change() @test => expect_session("session", 0);
fn void lsp_reads_open_files_and_reports_includes() @test => expect_session("include", 0);
fn void lsp_finds_definitions() @test => expect_session("definition", 0);
fn void lsp_shows_declarations_on_hover() @test => expect_session("hover", 0);
fn void lsp_completes_members_and_enumerators() @test => expect_session("completion", 0);

fn void lsp_completes_the_visible_names() @test
{
	String answers = run_session("completion_names", 0);
	// The predefined macros change with the versions, so the list is not compared whole.
	foreach (label : (String[]){ "value", "other", "add", "Color", "int", "if", "dup", "+" })
	{
		test::eq(answers.contains(string::tformat(`"label":"%s"`, label)), true);
	}
	test::eq(answers.contains(`"label":"inner"`), false);
	test::eq(answers.contains(`"range":{"start":{"line":4,"character":4},"end":{"line":4,"character":6}}`), true);
}
fn void lsp_knows_generic_functions() @test => expect_session("generics", 0);
fn void lsp_knows_namespaces() @test => expect_session("namespaces", 0);
fn void lsp_knows_methods() @test => expect_session("methods", 0);
