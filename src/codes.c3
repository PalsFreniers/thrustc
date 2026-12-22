module thrust;
import std::io;

<*
 The codes of the errors and warnings. The first two digits are the category, which is
 the page of the documentation that explains them: `thrust --explain <code>` prints it.
*>
enum Code : ushort (String id)
{
	// Preprocessor and literals: doc/pages/*/errors/preprocessor.md
	UNCLOSED_STRING        { "E0101" },
	UNCLOSED_CHARACTER     { "E0102" },
	LONG_CHARACTER         { "E0103" },
	LITERAL_RANGE          { "E0104" },
	UNCLOSED_CONDITION     { "E0105" },
	UNMATCHED_DIRECTIVE    { "E0106" },
	BRANCH_AFTER_ELSE      { "E0107" },
	DIRECTIVE_NAME         { "E0108" },
	DIRECTIVE_EXTRA        { "E0109" },
	DIRECTIVE_EXPRESSION   { "E0110" },
	CONDITION_EXTRA        { "E0111" },
	CONDITION_TYPE         { "E0112" },
	ERROR_DIRECTIVE        { "E0113" },
	DIRECTIVE_STRING       { "E0114" },
	PRAGMA_NAME            { "E0115" },
	PRAGMA_ARGUMENTS       { "E0116" },
	PRAGMA_CONFLICT        { "E0117" },
	EXPORT_SYMBOL          { "E0118" },
	PACK_ALIGNMENT         { "E0119" },
	EXPANSION_LIMIT_VALUE  { "E0120" },
	EXPANSION_LIMIT        { "E0121" },
	UNCLOSED_COMMENT       { "E0122" },
	HOOK_PRIORITY          { "E0123" },
	CALLER_PLACE_PARAMETER { "E0124" },
	CALLER_PLACE_ADDRESS   { "E0125" },
	NORETURN_RETURNS       { "E0126" },
	// Syntax and blocks: doc/pages/*/errors/syntax.md
	UNCLOSED_BLOCK         { "E0201" },
	EXPECTED_TOKEN         { "E0202" },
	TOP_LEVEL_ONLY         { "E0203" },
	FUNCTION_ONLY          { "E0204" },
	MISPLACED_KEYWORD      { "E0205" },
	GO_WITHOUT_CONDITION   { "E0206" },
	BRANCH_WITHOUT_GO      { "E0207" },
	UNMATCHED_END          { "E0208" },
	BLOCK_WITHOUT_GO       { "E0209" },
	GO_CONDITION           { "E0210" },
	EXPECTED_AS            { "E0211" },
	UNFINISHED_SIGNATURE   { "E0212" },
	SIGNATURE_SYNTAX       { "E0213" },
	FUNCTION_NAME          { "E0214" },
	ASM_SYNTAX             { "E0215" },
	ASM_NAME               { "E0216" },
	ASM_OPERAND            { "E0217" },
	// Definitions and names: doc/pages/*/errors/names.md
	UNKNOWN_WORD           { "E0301" },
	UNKNOWN_TYPE           { "E0302" },
	NOT_A_TYPE             { "E0303" },
	EXPECTED_TYPE          { "E0304" },
	REDEFINITION           { "E0305" },
	INTRINSIC_NAME         { "E0306" },
	DUPLICATE_NAME         { "E0307" },
	INCLUDE_NOT_FOUND      { "E0308" },
	BINDING_SYNTAX         { "E0309" },
	ADDROF_TARGET          { "E0310" },
	UNKNOWN_NAMESPACE      { "E0311" },
	PRIVATE_NAME           { "E0312" },
	AMBIGUOUS_NAME         { "E0313" },
	QUALIFIED_NAME         { "E0314" },
	METHOD_TYPE            { "E0315" },
	METHOD_RECEIVER        { "E0316" },
	REMOVED_WORD           { "E0317" },
	MODEL_CLAIM            { "E0318" },
	MODEL_CONVERSION       { "E0319" },
	MODEL_RESERVED         { "E0320" },
	MODEL_BOUND            { "E0321" },
	MODEL_SELF             { "E0322" },
	// Stack and types: doc/pages/*/errors/stack.md
	NOT_ENOUGH_VALUES      { "E0401" },
	OPERAND_TYPES          { "E0402" },
	LOOP_STACK             { "E0403" },
	BRANCH_STACK           { "E0404" },
	ARGUMENT_TYPE          { "E0405" },
	FUNCTION_RESULT        { "E0406" },
	INVALID_CAST           { "E0407" },
	BINDING_TYPE           { "E0408" },
	FLOAT_AS_INTEGER       { "E0409" },
	DEFER_STACK            { "E0410" },
	UNKNOWN_METHOD         { "E0411" },
	RECEIVER_KIND          { "E0412" },
	NOT_AN_OPTION          { "E0413" },
	TRY_RESULT             { "E0414" },
	VA_METHOD_FORM         { "E0416" },
	VA_REBIND_TARGET       { "E0417" },
	VA_REBIND_LIBRARY      { "E0418" },
	NOT_A_STRUCT           { "E0419" },
	STRUCT_AS_INTEGER      { "E0420" },
	// Memory and aggregates: doc/pages/*/errors/memory.md
	ALLOC_SIZE             { "E0501" },
	RECURSIVE_TYPE         { "E0502" },
	ARRAY_LIMIT            { "E0503" },
	DUPLICATE_MEMBER       { "E0504" },
	EMPTY_AGGREGATE        { "E0505" },
	UNION_AMBIGUOUS        { "E0506" },
	UNION_MISMATCH         { "E0507" },
	UNKNOWN_MEMBER         { "E0508" },
	NO_MEMBERS             { "E0509" },
	OFFSETOF_POINTER       { "E0510" },
	ARRAY_MEMBERS          { "E0511" },
	OUT_OF_BOUNDS          { "E0512" },
	INDEX_TYPE             { "E0513" },
	RANGE_SYNTAX           { "E0514" },
	UNKNOWN_LENGTH         { "E0515" },
	POINTER_EXPECTED       { "E0516" },
	STORE_TYPE             { "E0517" },
	// Enums: doc/pages/*/errors/enums.md
	ENUM_TYPE              { "E0601" },
	ENUMERATOR_NAME        { "E0602" },
	DUPLICATE_ENUMERATOR   { "E0603" },
	ENUM_FULL              { "E0604" },
	EMPTY_ENUM             { "E0605" },
	ENUMERATOR_VALUE       { "E0606" },
	FLAG_VALUE             { "E0607" },
	UNKNOWN_ENUMERATOR     { "E0608" },
	// Operators and function pointers: doc/pages/*/errors/operators.md
	OPERATOR_SYMBOL        { "E0701" },
	STRICT_UNARY           { "E0702" },
	OPERATOR_OPERANDS      { "E0703" },
	ACCESSOR_FORM          { "E0704" },
	OPERATOR_RESULT        { "E0705" },
	OPERATOR_DEFINED       { "E0706" },
	OPERATOR_COMPILE_TIME  { "E0707" },
	FUNCTION_TYPE_SYNTAX   { "E0708" },
	FUNCALL_TARGET         { "E0709" },
	OPERATOR_PARAMETERS    { "E0710" },
	// Compile time: doc/pages/*/errors/compile-time.md
	COMPILE_TIME_VALUES    { "E0801" },
	NOT_COMPILE_TIME       { "E0802" },
	OFFSET_ARGUMENT        { "E0803" },
	ASSERT_CONDITION       { "E0804" },
	ASSERTION_FAILED       { "E0805" },
	STATEFUL_ASSERTION     { "E0806" },
	NO_TYPE                { "E0807" },
	LATE_TYPE              { "E0808" },
	DIVISION_BY_ZERO       { "E0809" },
	ASSERT_RESULT          { "E0810" },
	// Program and targets: doc/pages/*/errors/program.md
	NO_ENTRY               { "E0901" },
	ENTRY_SIGNATURE        { "E0902" },
	HOOK_SIGNATURE         { "E0903" },
	LINUX_ONLY             { "E0904" },
	HOOK_TWICE             { "E0905" },
	KEEP_TARGET            { "E0906" },
	// Generics: doc/pages/*/errors/generics.md
	GENERIC_WITHOUT_TYPES  { "E1001" },
	TYPE_ARGUMENT_COUNT    { "E1002" },
	NOT_GENERIC            { "E1003" },
	TYPE_ARGUMENTS_SYNTAX  { "E1004" },
	TYPE_PARAMETERS_SYNTAX { "E1005" },
	DUPLICATE_TYPE_PARAMETER { "E1006" },
	TYPE_PARAMETER_CONFLICT { "E1007" },
	INSTANTIATION_LIMIT    { "E1008" },
	CONSTANT_PARAMETER_TYPE { "E1009" },
	CONSTANT_ARGUMENT      { "E1010" },
	PACK_ALONE             { "E1011" },
	NOT_A_PACK             { "E1012" },
	// Projects: doc/pages/*/errors/project.md
	PROJECT_BLOCK          { "E1101" },
	PROJECT_SETTING        { "E1102" },
	PROJECT_TARGET         { "E1103" },
	PROJECT_DEPENDENCY     { "E1104" },
	SSH_DEPENDENCY         { "W1101" },
	WARNING_DIRECTIVE      { "W0101" },
	UNKNOWN_PRAGMA         { "W0102" },
	UNUSED_PRAGMAS         { "W0103" },
	IGNORED_PRAGMAS        { "W0104" },
	DEPRECATED             { "W0105" },
	REPEATED_PRAGMA        { "W0106" },
	HIDDEN_NAME            { "W0301" },
	UNUSED_FUNCTION        { "W0302" },
	UNCHECKED_BOUNDS       { "W0501" },
	SIGNED_FLAGS           { "W0601" },
	SAME_TYPE              { "W0801" },
}

fn Code? find_code(String id)
{
	foreach (code : Code::values) if (code.id == id) return code;
	return NOT_FOUND~;
}

// The pages of the documentation that explain the codes, one per category, in order.
const String[] CATEGORY_PAGES = { "preprocessor", "syntax", "names", "stack", "memory", "enums", "operators", "compile-time", "program", "generics", "project" };
const String[] EXPLANATIONS = {
	(String)$embed("../doc/pages/en/errors/preprocessor.md"),
	(String)$embed("../doc/pages/en/errors/syntax.md"),
	(String)$embed("../doc/pages/en/errors/names.md"),
	(String)$embed("../doc/pages/en/errors/stack.md"),
	(String)$embed("../doc/pages/en/errors/memory.md"),
	(String)$embed("../doc/pages/en/errors/enums.md"),
	(String)$embed("../doc/pages/en/errors/operators.md"),
	(String)$embed("../doc/pages/en/errors/compile-time.md"),
	(String)$embed("../doc/pages/en/errors/program.md"),
	(String)$embed("../doc/pages/en/errors/generics.md"),
	(String)$embed("../doc/pages/en/errors/project.md"),
};

<*
 The section of the documentation that explains `code`, from its `## E0101:` heading to the next one.
*>
fn String? explanation(Code code)
{
	String heading = string::tformat("\n## %s:", code.id);
	foreach (page : EXPLANATIONS)
	{
		sz? start = page.index_of(heading);
		if (catch start) continue;
		String section = page[start + 1..];
		if (try end = section.index_of("\n## ")) section = section[:end];
		return section.trim();
	}
	return NOT_FOUND~;
}

<*
 Prints an explanation with a light formatting: a bold title, and colored code on a terminal.
*>
fn void print_explanation(String section)
{
	bool code = false;
	foreach (i, line : section.tsplit("\n"))
	{
		if (i == 0)
		{
			io::printn(colors_on(io::stdout()) ? string::tformat("%s%s%s", BOLD, line[3..], RESET) : line[3..]);
			continue;
		}
		if (line.starts_with("```"))
		{
			code = !code;
			io::printn(line);
			continue;
		}
		io::printn(code && colors_on(io::stdout()) ? string::tformat("\e[36m%s%s", line, RESET) : line);
	}
}
