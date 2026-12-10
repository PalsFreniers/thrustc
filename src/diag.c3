module thrust;
import std::io, std::os;

const int MAX_EXPANSION_NOTES = 10;

fn void note(Loc loc, String fmt, args...)
{
	io::eprintf("%s:%d:%d: NOTE: ", loc.file, loc.line, loc.col);
	io::eprintfn(fmt, ...args);
}

fn void warn(Token* token, String fmt, args...)
{
	io::eprintf("%s:%d:%d: WARNING: ", token.loc.file, token.loc.line, token.loc.col);
	io::eprintfn(fmt, ...args);
}

fn void report_at(Loc loc, String fmt, args...)
{
	io::eprintf("%s:%d:%d: ERROR: ", loc.file, loc.line, loc.col);
	io::eprintfn(fmt, ...args);
}

fn void report(Token* token, String fmt, args...)
{
	report_at(token.loc, fmt, ...args);
	int shown;
	for (Token* from = token.from; from; from = from.from)
	{
		if (shown++ == MAX_EXPANSION_NOTES)
		{
			io::eprintn("...\n... too many expansions ...\n...");
			break;
		}
		note(from.loc, "expanded from `%s`", from.text);
	}
}

fn void fail(Token* token, String fmt, args...) @noreturn
{
	report(token, fmt, ...args);
	os::exit(1);
}

fn void fail_at(Loc loc, String fmt, args...) @noreturn
{
	report_at(loc, fmt, ...args);
	os::exit(1);
}

fn void die(String fmt, args...) @noreturn
{
	io::eprint("[ERROR] ");
	io::eprintfn(fmt, ...args);
	os::exit(1);
}
