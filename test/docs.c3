module thrust;
import std::collections, std::io::file, std::io::path, std::sort;

const String DOC = "doc";

<*
 The examples that the pages of a language show, by `@example <name>` lines.
*>
fn List{String} doc_examples(String lang)
{
	List{String} names;
	String folder = string::tformat("%s/pages/%s", DOC, lang);
	foreach (page : path::ls(tmem, path::tnew(folder)!!, true, mask: "*.md")!!)
	{
		foreach (line : read_text(string::tformat("%s/%s", folder, (String)page)).tsplit("\n"))
		{
			if (line.starts_with("@example ")) names.push(line[9..].trim());
		}
	}
	sort::quicksort(&names);
	return names;
}

fn void doc_examples_behave_as_shown() @test
{
	foreach (name : doc_examples("en"))
	{
		String source = string::tformat("%s/examples/%s.thrt", DOC, name);
		String expected = string::tformat("%s/examples/%s.err", DOC, name);
		if (file::is_file(expected))
		{
			Run run = execute({ SELF }, { string::tformat("%s=%s", SOURCE_VARIABLE, source) });
			test::eq(run.code, 1);
			test::eq(run.err, read_text(expected));
			continue;
		}
		String output = string::tformat("%s/doc_%s", build_dir(), name);
		Options options = test_options(output);
		options.include_paths.push(string::tformat("%s/examples/lib", DOC));
		compile(&options, source, {});
		test::eq(execute({ output }).out, read_text(string::tformat("%s/examples/%s.out", DOC, name)));
	}
}

fn void doc_languages_show_the_same_examples() @test
{
	List{String} english = doc_examples("en");
	List{String} french = doc_examples("fr");
	test::eq(english.len(), french.len());
	foreach (i, name : english) test::eq(name, french[i]);
}
