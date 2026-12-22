module thrust;
import std::collections, std::io::file, std::core::ascii;

fn String read_source(String path)
{
	if (try text = open_document(path)) return text;
	char[]? data = file::load_temp(path);
	if (catch data) die("cannot read file `%s`", path);
	return ((String)data).treplace("\r\n", "\n");
}

excuse NOT_A_NUMBER;

<*
 Whether `word` is written as an integer, so that a failed parse means that it is too large.
*>
fn bool looks_like_integer(String word)
{
	if (word.len && (word[0] == '-' || word[0] == '+')) word = word[1..];
	String digits = "0123456789";
	if (word.len > 2 && word[0] == '0' && !word[1].is_digit())
	{
		switch (word[1])
		{
			case 'x': digits = "0123456789abcdefABCDEF";
			case 'o': digits = "01234567";
			case 'b': digits = "01";
			case 'd': break;
			default: return false;
		}
		word = word[2..];
	}
	if (!word.len) return false;
	foreach (c : word) if (!digits.contains_char(c)) return false;
	return true;
}

fn long? parse_int(String word)
{
	if (word.len > 2 && word[0] == '0')
	{
		switch (word[1])
		{
			case 'x': return (long)word[2..].to_ulong(16)!;
			case 'o': return (long)word[2..].to_ulong(8)!;
			case 'b': return (long)word[2..].to_ulong(2)!;
			case 'd': return (long)word[2..].to_ulong(10)!;
		}
	}
	long? signed = word.to_long();
	if (@ok(signed)) return signed;
	return (long)word.to_ulong()!;
}

<*
 A float has a point, an exponent or both (`1.5`, `1e-3`, `5E4`), or it is `+inf`, `-inf` or `nan`.
 The value is returned as the bits of a `double`.
*>
fn long? parse_real(String word)
{
	if (word == "+inf") return (long)0x7FF0000000000000;
	if (word == "-inf") return (long)0xFFF0000000000000;
	if (word == "nan") return (long)0x7FF8000000000000;
	sz i;
	if (i < word.len && (word[i] == '+' || word[i] == '-')) i++;
	sz digits = i;
	while (i < word.len && word[i].is_digit()) i++;
	if (i == digits) return NOT_A_NUMBER~;
	bool real;
	if (i < word.len && word[i] == '.')
	{
		sz fraction = ++i;
		while (i < word.len && word[i].is_digit()) i++;
		if (i == fraction) return NOT_A_NUMBER~;
		real = true;
	}
	if (i < word.len && (word[i] == 'e' || word[i] == 'E'))
	{
		i++;
		if (i < word.len && (word[i] == '+' || word[i] == '-')) i++;
		sz exponent = i;
		while (i < word.len && word[i].is_digit()) i++;
		if (i == exponent) return NOT_A_NUMBER~;
		real = true;
	}
	if (!real || i != word.len) return NOT_A_NUMBER~;
	double value = word.to_double()!;
	return (long)bitcast(value, ulong);
}

fn String unescape(String text)
{
	DString out;
	out.init(tmem);
	for (sz i = 0; i < text.len; i++)
	{
		char c = text[i];
		if (c != '\\' || i + 1 == text.len)
		{
			out.append_char(c);
			continue;
		}
		c = text[++i];
		switch (c)
		{
			case 'n':  out.append_char('\n');
			case 't':  out.append_char('\t');
			case 'r':  out.append_char('\r');
			case 'a':  out.append_char(7);
			case 'b':  out.append_char(8);
			case 'f':  out.append_char(12);
			case 'v':  out.append_char(11);
			case '\\': case '\'': case '"': out.append_char(c);
			case '\n': break;
			case 'x':
				if (i + 2 < text.len && text[i + 1].is_xdigit() && text[i + 2].is_xdigit())
				{
					out.append_char((char)text[i + 1 .. i + 2].to_uint(16)!!);
					i += 2;
				}
				else
				{
					out.append_string("\\x");
				}
			case '0'..'7':
				uint code = c - '0';
				for (int n = 0; n < 2 && i + 1 < text.len && text[i + 1] >= '0' && text[i + 1] <= '7'; n++) code = code * 8 + text[++i] - '0';
				out.append_char((char)code);
			default:
				out.append_char('\\');
				out.append_char(c);
		}
	}
	return out.str_view();
}

const String[] DIRECTIVES = { "#if", "#elif", "#ifdef", "#elifdef", "#ifndef", "#elifndef", "#else", "#end", "#error", "#warning", "#pragma" };

fn bool is_directive(String word)
{
	foreach (directive : DIRECTIVES) if (directive == word) return true;
	return false;
}

struct Lexer
{
	String            path;
	String            canonical;
	String            source;
	sz                position;
	sz                line_start;
	int               line;
	bool              first;
	Token*            from;
	List{Conditional} conditionals;
	int               saved_limit;
}

fn void Lexer.fail_after(&self, sz start, sz end, Loc loc, Code code, String message, String advice) @noreturn
{
	self.position = end;
	loc.len = (int)(end - start);
	report_at(loc, code, "%s", message);
	help("%s", advice);
	abort_compilation();
}

fn Lexer* new_lexer(String path, String source, String canonical = "", Token* from = null)
{
	return mem::tnew(Lexer, { .path = path, .canonical = canonical, .source = source, .line = 1, .first = true, .from = from, .saved_limit = -1 });
}

fn void Lexer.skip_line(&self)
{
	while (self.position < self.source.len && self.source[self.position] != '\n') self.position++;
	if (self.position < self.source.len)
	{
		self.position++;
		self.line++;
		self.line_start = self.position;
	}
	self.first = true;
}

<*
 Finds the next directive line while skipping raw text, without lexing it. As in C,
 a line starting with a directive inside a multi-line string of a skipped region is
 read as a directive.
*>
fn Token* Lexer.next_directive(&self)
{
	self.skip_line();
	while (self.position < self.source.len)
	{
		sz start = self.position;
		while (start < self.source.len && self.source[start] != '\n' && self.source[start].is_space()) start++;
		if (start < self.source.len && self.source[start] == '#')
		{
			sz end = start + 1;
			while (end < self.source.len && !self.source[end].is_space()) end++;
			String word = self.source[start .. end - 1];
			if (is_directive(word))
			{
				self.position = end;
				return mem::tnew(Token, { .text = word, .str = word, .loc = { self.path, self.line, (int)(start - self.line_start) + 1, (int)(end - start) }, .first = true });
			}
		}
		self.skip_line();
	}
	return null;
}

<*
 Returns the next token, or null at the end of the file. With `same_line` it stops at the end of the line.
*>
fn Token* Lexer.next(&self, bool same_line = false)
{
	String source = self.source;
	while (self.position < source.len)
	{
		char c = source[self.position];
		if (c == '\n')
		{
			if (same_line) return null;
			self.line++;
			self.line_start = ++self.position;
			self.first = true;
			continue;
		}
		if (c.is_space())
		{
			self.position++;
			continue;
		}
		sz start = self.position;
		Loc loc = { self.path, self.line, (int)(start - self.line_start) + 1, 0 };
		Token* token = mem::tnew(Token, { .loc = loc, .first = self.first });
		sz end = start + 1;
		switch (c)
		{
			case '"':
				while (end < source.len && source[end] != '"')
				{
					if (source[end] == '\\' && end + 1 < source.len) end++;
					if (source[end] == '\n')
					{
						self.line++;
						self.line_start = end + 1;
					}
					end++;
				}
				// Every error moves past its text, so that the compilation can resume after it.
				if (end >= source.len) self.fail_after(start, end, loc, UNCLOSED_STRING, "unclosed string literal", "close the string with `\"`, and write a `\"` inside it as `\\\"`");
				token.text = source[start + 1 .. end - 1];
				token.str = unescape(token.text);
				token.kind = STR;
				end++;
				if (end < source.len && source[end] == 'C')
				{
					token.kind = CSTR;
					end++;
				}
			case '\'':
				while (end < source.len && source[end] != '\'' && source[end] != '\n') end += source[end] == '\\' ? 2 : 1;
				if (end >= source.len || source[end] != '\'') self.fail_after(start, end, loc, UNCLOSED_CHARACTER, "unclosed character literal", "close the character with `'` on the same line");
				token.text = source[start + 1 .. end - 1];
				token.str = unescape(token.text);
				if (token.str.len != 1) self.fail_after(start, end + 1, loc, LONG_CHARACTER, "only a single byte is allowed inside of a character literal", "use a string for several bytes, characters outside of ASCII take several bytes in UTF-8");
				token.kind = CHAR;
				token.number = token.str[0];
				end++;
			default:
				while (end < source.len && !source[end].is_space()) end++;
				// `operator[T]`: the keyword, then the word of its type parameters.
				if (source[start .. end - 1].starts_with("operator[")) end = start + "operator".len;
				token.text = source[start .. end - 1];
				token.str = token.text;
				if (try number = parse_int(token.text))
				{
					token.kind = INT;
					token.number = number;
				}
				else if (looks_like_integer(token.text))
				{
					self.position = end;
					report(token, LITERAL_RANGE, "the literal `%s` is out of the range of 64 bit integers", token.text);
					help("the integers go from -9223372036854775808 to 18446744073709551615, use a float such as `1e20` for more");
					abort_compilation();
				}
				else if (try real = parse_real(token.text))
				{
					token.kind = FLOAT;
					token.number = real;
				}
				else if (try keyword = find_keyword(token.text))
				{
					token.kind = KEYWORD;
					token.keyword = keyword;
				}
				else if (token.text.starts_with("//"))
				{
					while (end < source.len && source[end] != '\n') end++;
					self.position = end;
					continue;
				}
				else if (token.text.starts_with("/*"))
				{
					sz close = start + 2;
					while (close + 1 < source.len && (source[close] != '*' || source[close + 1] != '/'))
					{
						if (source[close] == '\n')
						{
							self.line++;
							self.line_start = close + 1;
							self.first = true;
						}
						close++;
					}
					if (close + 1 >= source.len) self.fail_after(start, start + 2, loc, UNCLOSED_COMMENT, "unclosed block comment", "close the comment with `*/`, block comments do not nest");
					self.position = close + 2;
					continue;
				}
		}
		self.first = false;
		self.position = end;
		token.loc.len = (int)(end - start);
		return token;
	}
	return null;
}

fn Token*[] lex(String path, String source)
{
	Lexer* lexer = new_lexer(path, source);
	List{Token*} tokens;
	while (Token* token = lexer.next()) tokens.push(token);
	return tokens.array_view();
}
