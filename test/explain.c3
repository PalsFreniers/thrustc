module thrust;
import std::io::file, std::io::path, std::collections;

<*
 The page of the documentation that explains a category of codes, in a language.
*>
fn String error_page(String lang, String category) => read_text(string::tformat("%s/pages/%s/errors/%s.md", DOC, lang, category));

fn String page_of(Code code)
{
	int category = code.id[1..2].to_int()!!;
	test::@check(category >= 1 && category <= CATEGORY_PAGES.len, "%s has a page", code.id);
	return CATEGORY_PAGES[category - 1];
}

<*
 The sections of a page, each starting with its `## E0101: title` line.
*>
fn String[] sections(String page)
{
	String[] parts = page.tsplit("\n## ");
	return parts.len > 1 ? parts[1..] : {};
}

fn String[] thrust_blocks(String section)
{
	List{String} blocks;
	blocks.tinit();
	String[] parts = section.tsplit("```");
	for (sz i = 1; i < parts.len; i += 2) if (parts[i].starts_with("thrust\n")) blocks.push(parts[i][7..]);
	return blocks.array_view();
}

const String OPTIONS_MARKER = "// thrust ";

fn Run diagnose(String name, String source)
{
	String path = string::tformat("%s/%s.thrt", build_dir(), name);
	file::save(path, (char[])source)!!;
	List{String} environment;
	environment.tinit();
	environment.push(string::tformat("%s=%s", SOURCE_VARIABLE, path));
	// An example that needs options gives them on its first line: `// thrust --target elf-x64`.
	if (source.starts_with(OPTIONS_MARKER))
	{
		String[] words = source[OPTIONS_MARKER.len..].tsplit("\n")[0].tsplit(" ");
		foreach (i, word : words)
		{
			if (word == "--unsafe-arrays") environment.push(string::tformat("%s=1", UNSAFE_VARIABLE));
			if (word == "--tests") environment.push(string::tformat("%s=1", TESTS_VARIABLE));
			if (word == "--target" && i + 1 < words.len) environment.push(string::tformat("%s=%s", TARGET_VARIABLE, words[i + 1]));
		}
	}
	return execute({ SELF }, environment.array_view());
}

fn void every_code_is_explained_in_both_languages() @test
{
	foreach (code : Code::values)
	{
		String heading = string::tformat("\n## %s:", code.id);
		foreach (String lang : { "en", "fr" }) test::@check(error_page(lang, page_of(code)).contains(heading), "%s is explained in %s", code.id, lang);
		test::@check(@ok(explanation(code)), "the compiler knows the explanation of %s", code.id);
	}
}

fn void explained_codes_exist_in_their_category() @test
{
	foreach (category : CATEGORY_PAGES)
	{
		foreach (String lang : { "en", "fr" })
		{
			foreach (section : sections(error_page(lang, category)))
			{
				Code? code = find_code(section[:5]);
				test::@check(@ok(code), "%s is a code", section[:5]);
				test::eq(page_of(code!!), category);
			}
		}
	}
}

<*
 The examples of the project errors are `project.phrt` files, next to a `main.thrt` that compiles.
*>
fn Run build_project(String name, String project)
{
	String directory = string::tformat("%s/%s", build_dir(), name);
	(void)path::mkdir(directory, true);
	file::save(string::tformat("%s/project.phrt", directory), (char[])project)!!;
	file::save(string::tformat("%s/main.thrt", directory), (char[])"fn main -> int as 0 end\n")!!;
	return thrust({ "build", "-s" }, directory);
}

fn void the_languages_show_the_same_examples() @test
{
	foreach (category : CATEGORY_PAGES)
	{
		String[] english = sections(error_page("en", category));
		String[] french = sections(error_page("fr", category));
		test::eq(english.len, french.len);
		foreach (i, section : english)
		{
			test::eq(section[:5], french[i][:5]);
			String[] blocks = thrust_blocks(section);
			String[] translated = thrust_blocks(french[i]);
			test::eq(blocks.len, translated.len);
			foreach (j, block : blocks) test::eq(block, translated[j]);
		}
	}
}

fn void the_examples_give_their_code_and_the_fixes_compile() @test
{
	foreach (category : CATEGORY_PAGES)
	{
		foreach (section : sections(error_page("en", category)))
		{
			String id = section[:5];
			String[] blocks = thrust_blocks(section);
			test::@check(blocks.len == 2, "%s has an example and a fix", id);
			bool warning = id[0] == 'W';
			bool project = category == "project";
			Run wrong = project ? build_project(string::tformat("explain_%s", id), blocks[0]) : diagnose(string::tformat("explain_%s", id), blocks[0]);
			test::@check(wrong.err.contains(string::tformat("[%s %s]", warning ? "WARNING" : "ERROR", id)), "the example of %s gives it:\n%s", id, wrong.err);
			// A git dependency of a project that warns is cloned, which fails without the network.
			if (!(warning && project)) test::eq(wrong.code, warning ? 0 : 1);
			Run fixed = project ? build_project(string::tformat("explain_%s_fixed", id), blocks[1]) : diagnose(string::tformat("explain_%s_fixed", id), blocks[1]);
			test::@check(fixed.code == 0 && !fixed.err.len, "the fix of %s compiles:\n%s", id, fixed.err);
		}
	}
}

fn void explanations_start_with_their_title() @test
{
	String section = explanation(UNCLOSED_STRING)!!;
	test::@check(section.starts_with("## E0101: unclosed string literal\n"), "the title comes first");
	test::@check(!section.contains("\n## "), "only one section");
}
