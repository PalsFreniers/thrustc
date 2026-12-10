module thrust;

fn void parse_int_literals() @test
{
	test::eq(parse_int("42")!!, 42);
	test::eq(parse_int("-7")!!, -7);
	test::eq(parse_int("0xff")!!, 255);
	test::eq(parse_int("0o17")!!, 15);
	test::eq(parse_int("0b101")!!, 5);
	test::eq(parse_int("0d12")!!, 12);
	test::eq(parse_int("18446744073709551615")!!, -1);
}

fn void parse_int_rejects_words() @test
{
	foreach (String word : { "foo", "-", "+", "0x", "0b", "1e5", "0xzz", "dup" }) test::@check(!@ok(parse_int(word)), "%s", word);
}

fn void unescape_sequences() @test
{
	test::eq(unescape("a\\nb\\tc"), "a\nb\tc");
	test::eq(unescape("\\\\ \\\" \\'"), "\\ \" '");
	test::eq(unescape("\\x41\\101\\0"), "AA\0");
	test::eq(unescape("\\q"), "\\q");
}

fn void lex_token_kinds() @test
{
	Token*[] tokens = lex("f.thrt", "12 foo if 'a' \"hi\" \"cs\"C");
	test::eq(tokens.len, 6);
	test::eq(tokens[0].kind, TokenKind.INT);
	test::eq(tokens[0].number, 12);
	test::eq(tokens[1].kind, TokenKind.WORD);
	test::eq(tokens[1].text, "foo");
	test::eq(tokens[2].kind, TokenKind.KEYWORD);
	test::eq(tokens[2].keyword, Keyword.IF);
	test::eq(tokens[3].kind, TokenKind.CHAR);
	test::eq(tokens[3].number, 'a');
	test::eq(tokens[4].kind, TokenKind.STR);
	test::eq(tokens[4].str, "hi");
	test::eq(tokens[5].kind, TokenKind.CSTR);
	test::eq(tokens[5].str, "cs");
}

fn void lex_keywords_and_operators() @test
{
	Token*[] tokens = lex("f.thrt", "during go define addin -> <<>> !?! ,64");
	test::eq(tokens.len, 8);
	test::eq(tokens[0].keyword, Keyword.WHILE);
	test::eq(tokens[1].keyword, Keyword.DO);
	test::eq(tokens[2].keyword, Keyword.MACRO);
	test::eq(tokens[3].keyword, Keyword.INCLUDE);
	test::eq(tokens[4].keyword, Keyword.ARROW);
	test::eq(tokens[5].kind, TokenKind.WORD);
	test::eq(tokens[7].text, ",64");
}

fn void lex_locations() @test
{
	Token*[] tokens = lex("f.thrt", "1 22\n  abc\n\n\tx");
	test::eq(tokens.len, 4);
	test::eq(tokens[1].loc.line, 1);
	test::eq(tokens[1].loc.col, 3);
	test::eq(tokens[2].loc.line, 2);
	test::eq(tokens[2].loc.col, 3);
	test::eq(tokens[3].loc.line, 4);
	test::eq(tokens[3].loc.col, 2);
	test::eq(tokens[3].loc.file, "f.thrt");
}

fn void lex_skips_comments() @test
{
	Token*[] tokens = lex("f.thrt", "1 // two three\n// whole line\n4 a//b");
	test::eq(tokens.len, 3);
	test::eq(tokens[1].number, 4);
	test::eq(tokens[2].text, "a//b");
}

fn void lex_strings() @test
{
	Token*[] tokens = lex("f.thrt", "\"a\\\"b\" \"\\\\\" \"\" \"two\nlines\" after");
	test::eq(tokens.len, 5);
	test::eq(tokens[0].str, "a\"b");
	test::eq(tokens[1].str, "\\");
	test::eq(tokens[2].str, "");
	test::eq(tokens[3].str, "two\nlines");
	test::eq(tokens[4].text, "after");
	test::eq(tokens[4].loc.line, 2);
}

fn void lex_characters() @test
{
	Token*[] tokens = lex("f.thrt", "'a' '\\n' '\\'' '\\x41'");
	test::eq(tokens[0].number, 'a');
	test::eq(tokens[1].number, '\n');
	test::eq(tokens[2].number, '\'');
	test::eq(tokens[3].number, 'A');
}

fn void derived_tokens_remember_their_origin() @test
{
	Token*[] tokens = lex("f.thrt", "origin");
	Token* copy = tokens[0].expanded_from(tokens[0]);
	test::eq(copy.depth, 1);
	test::@check(copy.from == tokens[0], "origin");
	Token* synthetic = tokens[0].like(WORD, "made");
	test::eq(synthetic.text, "made");
	test::eq(synthetic.loc.col, tokens[0].loc.col);
}

fn void tokens_know_if_they_start_a_line() @test
{
	Token*[] tokens = lex("f.thrt", "a b\n  c\n\n// d\ne \"x\ny\" f\n");
	test::@check(tokens[0].first, "a");
	test::@check(!tokens[1].first, "b");
	test::@check(tokens[2].first, "c");
	test::@check(tokens[3].first, "e");
	test::@check(!tokens[4].first, "string");
	test::@check(!tokens[5].first, "f after a multi-line string");
}

fn void the_lexer_can_stop_at_the_end_of_a_line() @test
{
	Lexer* lexer = new_lexer("f.thrt", "a b // c\nd");
	test::eq(lexer.next(true).text, "a");
	test::eq(lexer.next(true).text, "b");
	test::@check(lexer.next(true) == null, "end of the line");
	test::eq(lexer.next().text, "d");
	test::@check(lexer.next() == null, "end of the file");
}

fn void directive_scanning_skips_raw_lines() @test
{
	Lexer* lexer = new_lexer("f.thrt", "junk \"open\n  #else rest\n#end");
	Token* first = lexer.next_directive();
	test::eq(first.text, "#else");
	test::eq(first.loc.line, 2);
	test::eq(first.loc.col, 3);
	test::eq(lexer.next_directive().text, "#end");
	test::@check(lexer.next_directive() == null, "no more directives");
}
