module thrust;
import std::collections;

const sz NO_ADDR = -1;
const sz LATE_ADDR = -2;

enum OpKind : char (String label)
{
	PUSH          { "push" },
	PUSH_STR      { "push str" },
	PUSH_CSTR     { "push cstr" },
	PUSH_MEM      { "push mem" },
	PUSH_LOCAL    { "push local" },
	PUSH_BINDING  { "push binding" },
	BIND          { "bind" },
	SPILL         { "spill" },
	SPILL_ADDR    { "spill address" },
	PACK          { "pack" },
	RESTORE       { "restore" },
	SLICE         { "slice" },
	RANGE         { "range" },
	VIEW          { "view" },
	AT_OPEN       { "at" },
	INDEX         { "index" },
	PUSH_FN       { "push function" },
	FUNCALL       { "funcall" },
	EXPECT        { "expect" },
	MEMBER        { "member" },
	MEMBER_ADDR   { "member address" },
	CAST          { "cast" },
	TYPEIS        { "typeis" },
	STATIC_ASSERT { "static assert" },
	INTRINSIC     { "intrinsic" },
	IF            { "if" },
	ELIF          { "elif" },
	ELSE          { "else" },
	END           { "end" },
	WHILE         { "while" },
	DO            { "do" },
	FUNCTION      { "func" },
	FRAME         { "stack frame" },
	RETURN        { "return" },
	CALL          { "call" },
	DEFER         { "defer" },
	DEFER_END     { "end of defer" },
	METHOD        { "method" },
	TRY_CHECK     { "try" },
	TRY_RETURN    { "return of try" },
	TRY_VALUE     { "value of try" },
	UNWRAP        { "unwrap" },
	ASSERT_OPEN   { "assert" },
	ASSERT_CHECK  { "end of assert" },
	ASM           { "asm" },
	VA_OPEN       { "va_init" },
	VA_CLOSE      { "end of va_init" },
	VA_REBIND     { "va_rebind" },
	MODEL_CAST    { "model cast" },
	FLATOUT       { "flatout" },
}

struct Variable
{
	String name;
	Token* token;
	long   offset;
	long   size;
	Symbol* type;
}

struct Constant
{
	String   name;
	Token*   token;
	DataType type;
	long     value;
}

struct Function
{
	Token*         token;
	String         name;
	sz             addr;
	sz             last;
	Signature      signature;
	bool           external;
	bool           internal;
	String         export_name;
	InlineMode     inline_mode;
	List{Variable} locals;
	bool           failed;
	bool           test;    // A `test` block of a file of `tests/`.
	bool           caller_place; // Its last parameter, a `str`, is given by the compiler: the place of the call.
	bool           noreturn;
	List{String}   packs;   // Of an instance, its parameters `T... values`: each word `values` pushes all their values.
	Symbol*[]      pack;    // The types of the pack `T...` of an instance.
	List{Function*} uses;   // The functions that its code names, filled while it is lowered.
	List{sz}       tables;  // The tables of models that it takes, by their index in `Unit.tables`.
	bool           kept;    // Named by `#pragma keep`: emitted even when nothing calls it.
	bool           reached; // From the roots of the program, see `Unit.reach`.
	bool           is_private;
	bool           library; // Of the standard library or of a dependency: never said unused.
}

enum StepKind : char
{
	VALUE,
	APPLY,
	QUERY,
}

<*
 One operation of a compile time expression that has to wait for the lowering
 of its function, because it asks for the type of an `any` binding.
*>
struct Step
{
	StepKind  kind;
	Cell      cell;
	Intrinsic intrinsic;
	DataType  type;
	Token*    token;
	long      binding;
	Symbol*   query;
}

struct Op
{
	OpKind    kind;
	Token*    token;
	long      operand;
	DataType  type;
	Intrinsic intrinsic;
	String    text;
	Function* function;
	long      depth;
	long      count;
	Symbol*   symbol;
	Symbol*   subject;
	Step[]    steps;
	long[]    indices;
	Symbol*[] bound;
	String    space;     // The namespace of a method call, for the private methods.
	AsmBlock* block;     // Of an `asm` in a function.
}

<*
 A function of `#pragma atinit` or `#pragma atexit`, with its priority.
*>
struct Hook
{
	Function* function;
	long      priority;
	Token*    token;    // Its name in the pragma.
}

struct Program
{
	List{Op}        ops;
	List{Function*} functions;
	List{Method}    methods;
	List{Variable}  globals;
	List{Constant}  constants;
	List{Operator}  operators;
	long            memory;
	long            word;
	String          entry;
	String          path;
	List{String}    link_args;
	List{Function*} tests;
	List{Hook}      inits;
	List{Hook}      exits;
	Function*       init;   // `thrust::init` and `thrust::fini`, which the compiler defines.
	Function*       fini;
	Function*       arguments; // `std::crt::arguments` of a library: first in `.init_array`, with argc, argv and envp.
	List{String}    module_asm; // The lines of the `asm` blocks outside of the functions.
}

fn Function* Program.find(&self, String name)
{
	foreach (function : self.functions) if (function.name == name) return function;
	return null;
}
