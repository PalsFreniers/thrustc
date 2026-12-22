module thrust;

excuse MISSING;

<*
 Types are small handles into a table. `int` and `uint` have the size of the word of the target, and
 `int64`/`int32` is the same type as `int` when it has that size (see `int_type`).
*>
typedef DataType = uint;

const DataType INT     = (DataType)0;
const DataType UINT    = (DataType)1;
const DataType PTR     = (DataType)2;
const DataType BOOL    = (DataType)3;
const DataType STRING  = (DataType)4;
const DataType INT8    = (DataType)5;
const DataType INT16   = (DataType)6;
const DataType INT32   = (DataType)7;
const DataType INT64   = (DataType)8;
const DataType UINT8   = (DataType)9;
const DataType UINT16  = (DataType)10;
const DataType UINT32  = (DataType)11;
const DataType UINT64  = (DataType)12;
const DataType STR_TYPE = (DataType)13;
const DataType FLOAT32  = (DataType)14;
const DataType FLOAT64  = (DataType)15;
const DataType VA_LIST  = (DataType)16;
const DataType CVA_LIST = (DataType)17;
const DataType NO_TYPE = (DataType)0xFFFFFFFF;

const uint BUILTIN_TYPES = 18;
const uint MAX_TYPES = 2048;

enum TypeKind : char
{
	INTEGER,
	FLOAT,
	BOOLEAN,
	POINTER,
	TEXT,
	STRUCTURE,
	NOMINAL,
	FUNCTION,
	UNION,
}

struct TypeInfo
{
	TypeKind kind;
	int      bits;
	bool     is_signed;
	DataType pointee;
	Symbol*  symbol;
	String   name;
	Signature signature;
	bool     enumeration;
	bool     slice;
	long     count;
	bool     flags;
}

<*
 shortcut: a fixed table that is reset for every parsed program, grow it if a program needs more types.
*>
TypeInfo[MAX_TYPES] type_table;
uint type_count;

fn void reset_types()
{
	type_count = BUILTIN_TYPES;
	String[] names = { "int", "uint", "ptr", "bool", "str", "int8", "int16", "int32", "int64", "uint8", "uint16", "uint32", "uint64" };
	foreach (i, name : names) type_table[i] = { .kind = INTEGER, .pointee = NO_TYPE, .name = name };
	type_table[(uint)INT].is_signed = true;
	type_table[(uint)PTR].kind = POINTER;
	type_table[(uint)BOOL].kind = BOOLEAN;
	type_table[(uint)STRING].kind = TEXT;
	for (uint i = 5; i < 9; i++) type_table[i].is_signed = true;
	for (uint i = 5; i < 13; i++) type_table[i].bits = 8 << ((i - 5) % 4);
	type_table[(uint)STR_TYPE] = { .kind = STRUCTURE, .pointee = NO_TYPE, .name = "str" };
	type_table[(uint)FLOAT32] = { .kind = FLOAT, .bits = 32, .pointee = NO_TYPE, .name = "float32" };
	type_table[(uint)FLOAT64] = { .kind = FLOAT, .bits = 64, .pointee = NO_TYPE, .name = "float64" };
	// An address that only the methods of `va_list` read: as a `type ptr as va_list`, it only compares.
	type_table[(uint)VA_LIST] = { .kind = NOMINAL, .pointee = PTR, .name = "va_list" };
	// The `va_list` of C that `va_rebind` makes, for the functions written in C.
	type_table[(uint)CVA_LIST] = { .kind = NOMINAL, .pointee = PTR, .name = "Cva_list" };
}

fn TypeInfo* DataType.info(self)
{
	if (type_count == 0) reset_types();
	return &type_table[(uint)self];
}

fn bool DataType.is_int(self) => self.info().kind == INTEGER;
fn bool DataType.is_float(self) => self.info().kind == FLOAT;
fn bool DataType.is_signed(self) => self.info().is_signed;
fn bool DataType.is_pointer(self) => self.info().kind == POINTER;
fn bool DataType.is_typed_pointer(self) => self.info().kind == POINTER && self.info().pointee != NO_TYPE;
fn bool DataType.is_struct(self) => self.info().kind == STRUCTURE;
fn bool DataType.is_union(self) => self.info().kind == UNION;
fn bool DataType.is_array(self) => self.info().count > 0;
fn bool DataType.is_slice(self) => self.info().slice;
fn bool DataType.has_fields(self) => self.info().kind == STRUCTURE || self.info().kind == UNION;
fn bool DataType.is_nominal(self) => self.info().kind == NOMINAL;
fn bool DataType.is_enum(self) => self.info().enumeration;
fn bool DataType.is_flags(self) => self.info().flags;
fn bool DataType.is_function(self) => self.info().kind == FUNCTION;
fn bool DataType.is_address(self) => self.info().kind == POINTER || self.info().kind == FUNCTION;

<*
 The type that a nominal type is made of, which gives its representation.
*>
fn DataType DataType.base(self)
{
	DataType type = self;
	while (type.info().kind == NOMINAL) type = type.info().pointee;
	return type;
}
fn DataType DataType.pointee(self) => self.info().pointee;

fn String DataType.label(self)
{
	// In one pass: the pointers of the instances of generic functions can be nested deeply.
	DString text;
	text.tinit();
	DataType type = self;
	while (type.is_typed_pointer())
	{
		text.append("ptr ");
		type = type.pointee();
	}
	TypeInfo* info = type.info();
	if (info.kind == FUNCTION)
	{
		text.append(function_label(&info.signature));
	}
	else
	{
		text.append((info.kind == STRUCTURE || info.kind == UNION) && info.symbol ? info.symbol.name : info.name);
	}
	return text.str_view();
}

<*
 Width in bits of a value of this type, `word` being the width of the target word.
*>
fn int DataType.width(self, int word)
{
	TypeInfo* info = self.base().info();
	switch (info.kind)
	{
		case BOOLEAN: return 1;
		case INTEGER: return info.bits ? info.bits : word;
		case FLOAT:   return info.bits;
		default:      return word;
	}
}

fn long DataType.bytes(self, long word)
{
	TypeInfo* info = self.base().info();
	switch (info.kind)
	{
		case BOOLEAN:   return 1;
		case STRUCTURE: case UNION: return info.symbol.size;
		case INTEGER:   return info.bits ? info.bits / 8 : word;
		case FLOAT:     return info.bits / 8;
		default:        return word;
	}
}

fn long DataType.align(self, long word)
{
	TypeInfo* info = self.base().info();
	return info.kind == STRUCTURE || info.kind == UNION ? info.symbol.align : self.bytes(word);
}

fn String function_label(Signature* signature)
{
	DString text;
	text.init(tmem);
	text.append("fn");
	if (signature.ins.len()) text.appendf(" %s", describe_types(&signature.ins));
	if (signature.outs.len()) text.appendf(" -> %s", describe_types(&signature.outs));
	text.append(" end");
	return text.str_view();
}

<*
 Function types are the same when their types are, a `type` declaration is what makes a distinct one.
*>
fn DataType function_type_of(Signature* signature)
{
	if (type_count == 0) reset_types();
	for (uint i = BUILTIN_TYPES; i < type_count; i++)
	{
		if (type_table[i].kind != FUNCTION) continue;
		Signature* other = &type_table[i].signature;
		if (other.ins.len() == signature.ins.len() && other.outs.len() == signature.outs.len() && other.ins.array_view() == signature.ins.array_view() && other.outs.array_view() == signature.outs.array_view()) return (DataType)i;
	}
	if (type_count == MAX_TYPES) die("the program uses too many types");
	type_table[type_count] = { .kind = FUNCTION, .pointee = NO_TYPE, .signature = { .ins = signature.ins, .outs = signature.outs } };
	return (DataType)type_count++;
}

fn DataType pointer_to(DataType pointee)
{
	if (type_count == 0) reset_types();
	for (uint i = BUILTIN_TYPES; i < type_count; i++)
	{
		if (type_table[i].kind == POINTER && type_table[i].pointee == pointee) return (DataType)i;
	}
	if (type_count == MAX_TYPES) die("the program uses too many types");
	type_table[type_count] = { .kind = POINTER, .pointee = pointee, .name = "ptr" };
	return (DataType)type_count++;
}

fn DataType nominal_of(DataType source, String name)
{
	if (type_count == 0) reset_types();
	if (type_count == MAX_TYPES) die("the program uses too many types");
	type_table[type_count] = { .kind = NOMINAL, .pointee = source, .name = name };
	return (DataType)type_count++;
}

fn DataType enum_of(DataType base, String name, bool flags)
{
	DataType type = nominal_of(base, name);
	type.info().enumeration = true;
	type.info().flags = flags;
	return type;
}

<*
 Every `struct` declaration is a type of its own, an `alias` of it is the same type.
*>
fn DataType structure_of(Symbol* symbol, TypeKind kind = STRUCTURE)
{
	if (type_count == 0) reset_types();
	if (type_count == MAX_TYPES) die("the program uses too many types");
	type_table[type_count] = { .kind = kind, .pointee = NO_TYPE, .symbol = symbol };
	return (DataType)type_count++;
}

<*
 `array T` and the `alloc T name N end` members are interned: one type for each element type, and count.
*>
fn DataType? find_aggregate(DataType element, long count, bool slice)
{
	for (uint i = BUILTIN_TYPES; i < type_count; i++)
	{
		TypeInfo* info = &type_table[i];
		if (info.pointee == element && info.count == count && info.slice == slice && info.kind == STRUCTURE) return (DataType)i;
	}
	return NO_ENUM_VALUE~;
}

<*
 The integer type of a width. A width equal to the word is `int` or `uint`.
*>
fn DataType int_type(int bits, bool is_signed, int word)
{
	if (bits == word) return is_signed ? INT : UINT;
	uint index = (bits == 8 ? 0 : (bits == 16 ? 1 : (bits == 32 ? 2 : 3)));
	return (DataType)((is_signed ? 5 : 9) + index);
}

fn bool DataType.is_unsigned_wide(self, int word) => self.is_int() && !self.is_signed() && self.width(word) == 64;

enum Keyword : char (String word)
{
	IF       { "if" },
	ELIF     { "elif" },
	ELSE     { "else" },
	END      { "end" },
	WHILE    { "during" },
	DO       { "go" },
	MACRO    { "define" },
	INCLUDE  { "addin" },
	MEMORY   { "alloc" },
	FUNCTION { "fn" },
	CONST    { "const" },
	OFFSET   { "offset" },
	RESET    { "reset" },
	ASSERT   { "static_assert" },
	TRUE     { "true" },
	FALSE    { "false" },
	NULL     { "null" },
	AS       { "as" },
	ARROW    { "->" },
	SIZEOF   { "sizeof" },
	EXTERN   { "extern" },
	STRUCT   { "struct" },
	ALIAS    { "alias" },
	RET      { "ret" },
	OFFSETOF { "offsetof" },
	LET      { "let" },
	PEEK     { "peek" },
	IN       { "in" },
	ISTYPE   { "istype" },
	UNION    { "union" },
	AT       { "at" },
	FUNCALL  { "funcall" },
	TYPE     { "type" },
	ENUM     { "enum" },
	OPERATOR { "operator" },
	STRICT   { "strict" },
	ADDROF   { "addrof" },
	ALIGNOF  { "alignof" },
	NAMESPACE { "namespace" },
	USE      { "use" },
	PRIVATE  { "private" },
	DEFER    { "defer" },
	TRY      { "try" },
	UNWRAP   { "unwrap" },
	TEST     { "test" },
	ASSERTION { "assert" },
	ASM      { "asm" },
	VA_INIT  { "va_init" },
	FLATOUT  { "flatout" },
	TYPEID   { "typeid" },
	VA_REBIND { "va_rebind" },
	MODEL    { "model" },
	EACH     { "each" },
	COUNTOF  { "countof" },
}

enum TokenKind : char (String label)
{
	WORD    { "a word" },
	INT     { "an integer" },
	FLOAT   { "a float" },
	STR     { "a string" },
	CSTR    { "a C-style string" },
	CHAR    { "a character" },
	KEYWORD { "a keyword" },
	MARK    { "a mark" },   // Read by `next`, never parsed: binds `text` to `bound`, or undoes the last binding without it.
}

struct Loc
{
	String file;
	int    line;
	int    col;
	int    len;
}

struct Token
{
	TokenKind kind;
	Keyword   keyword;
	String    text;
	String    str;
	long      number;
	Loc       loc;
	Token*    from;
	int       depth;
	bool      first;
	bool      instance;  // The use of a generic function that its words were instantiated from.
	bool      replay;    // A `defer` whose words are compiled where its block ends.
	Symbol*   bound;     // Of a mark: the type that its name takes.
}

fn Token* Token.like(&self, TokenKind kind, String text, Keyword keyword = END)
{
	return mem::tnew(Token, {
		.kind = kind, .keyword = keyword, .text = text, .str = text,
		.loc = self.loc, .from = self, .depth = self.depth + 1,
	});
}

fn Token* Token.expanded_from(&self, Token* origin)
{
	Token* copy = mem::tnew(Token, *self);
	copy.from = origin;
	copy.depth = origin.depth + 1;
	return copy;
}

fn Keyword? find_keyword(String word)
{
	foreach (keyword : Keyword::values) if (keyword.word == word) return keyword;
	return MISSING~;
}
