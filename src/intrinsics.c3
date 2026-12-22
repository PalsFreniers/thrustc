module thrust;

enum Intrinsic : char (String word, int pops)
{
	PLUS     { "+",    2 },
	MINUS    { "-",    2 },
	MUL      { "*",    2 },
	DIV      { "/",    2 },
	MOD      { "%",    2 },
	SHR      { ">>",   2 },
	SHL      { "<<",   2 },
	AND      { "&",    2 },
	OR       { "|",    2 },
	XOR      { "^",    2 },
	NOT      { "~",    1 },
	INV      { "!",    1 },
	EQ       { "=",    2 },
	NE       { "!=",   2 },
	GT       { ">",    2 },
	LT       { "<",    2 },
	GE       { ">=",   2 },
	LE       { "<=",   2 },
	MAX      { "[+]",  2 },
	MIN      { "[-]",  2 },
	DUP      { "dup",  1 },
	SWAP     { "<>",   2 },
	SWAP2    { "<<>>", 4 },
	DROP     { "_",    1 },
	OVER     { "<+>",  2 },
	ROT      { "<->",  3 },
	LOAD     { ",8",   1 },
	LOAD16   { ",16",  1 },
	LOAD32   { ",32",  1 },
	LOAD64   { ",64",  1 },
	STORE    { ".8",   2 },
	STORE16  { ".16",  2 },
	STORE32  { ".32",  2 },
	STORE64  { ".64",  2 },
	LOAD_T   { ",",    1 },
	STORE_T  { ".",    2 },
	CAST     { "@",    1 },
	HERE     { "!?!",  0 },
	SYSCALL0 { "call0", 1 },
	SYSCALL1 { "call1", 2 },
	SYSCALL2 { "call2", 3 },
	SYSCALL3 { "call3", 4 },
	SYSCALL4 { "call4", 5 },
	SYSCALL5 { "call5", 6 },
	SYSCALL6 { "call6", 7 },
	AT       { "at",   2 }, // A keyword, here for `operator at`: a container and one index at least.
}

fn Intrinsic? find_intrinsic(String word)
{
	if (word == "@") return MISSING~;
	switch (word)
	{
		case "=>": return GE;
		case "=<": return LE;
	}
	foreach (intrinsic : Intrinsic::values) if (intrinsic.word == word) return intrinsic;
	return MISSING~;
}
