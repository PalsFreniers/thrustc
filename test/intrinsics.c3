module thrust;

fn Stack stack_of(DataType... types)
{
	Stack stack;
	foreach (i, type : types) stack.push({ type, i + 1, false, null, string::tformat("%%v%d", i), {} });
	return stack;
}

fn Stack known_stack(DataType type, long... values)
{
	Stack stack;
	foreach (value : values) stack.push(known_cell(type, value, null, 64));
	return stack;
}

fn String shape(Stack* stack) => describe_stack(stack);

fn void intrinsic_lookup() @test
{
	test::eq(find_intrinsic("+")!!, Intrinsic.PLUS);
	test::eq(find_intrinsic("<<>>")!!, Intrinsic.SWAP2);
	test::eq(find_intrinsic("call6")!!, Intrinsic.SYSCALL6);
	test::eq(find_intrinsic("=>")!!, Intrinsic.GE);
	test::eq(find_intrinsic("=<")!!, Intrinsic.LE);
	test::@check(!@ok(find_intrinsic("nope")), "unknown word");
}

fn void arithmetic_typing() @test
{
	test::eq(result_type(PLUS, INT, INT)!!, INT);
	test::eq(result_type(PLUS, INT, PTR)!!, PTR);
	test::eq(result_type(PLUS, PTR, INT)!!, PTR);
	test::@check(!@ok(result_type(PLUS, PTR, PTR)), "ptr + ptr");
	test::@check(!@ok(result_type(PLUS, BOOL, INT)), "bool + int");
	test::eq(result_type(MINUS, PTR, PTR)!!, INT);
	test::eq(result_type(MINUS, INT, PTR)!!, PTR);
	test::@check(!@ok(result_type(MINUS, PTR, INT)), "int - ptr");
	foreach (Intrinsic op : { MUL, DIV, MOD, SHR, SHL, MAX, MIN }) test::eq(result_type(op, INT, INT)!!, INT);
	test::@check(!@ok(result_type(MUL, PTR, INT)), "ptr * int");
}

fn void logic_typing() @test
{
	foreach (Intrinsic op : { EQ, NE, GT, LT, GE, LE }) test::eq(result_type(op, INT, INT)!!, BOOL);
	test::eq(result_type(EQ, PTR, PTR)!!, BOOL);
	test::@check(!@ok(result_type(EQ, pointer_to(INT), pointer_to(BOOL))), "ptr int = ptr bool");
	test::eq(result_type(AND, BOOL, BOOL)!!, BOOL);
	test::eq(result_type(XOR, INT, INT)!!, INT);
	test::@check(!@ok(result_type(OR, INT, BOOL)), "int | bool");
	test::@check(!@ok(result_type(AND, PTR, PTR)), "ptr & ptr");
	test::eq(result_type(NOT, INT, INT)!!, INT);
	test::eq(result_type(INV, BOOL, INT)!!, BOOL);
	test::@check(!@ok(result_type(INV, INT, INT)), "!int");
}

fn void folding_values() @test
{
	test::eq(fold_value(PLUS, 3, 4, INT, 64, null), 7);
	test::eq(fold_value(MINUS, 3, 10, INT, 64, null), 7);
	test::eq(fold_value(MUL, 3, 4, INT, 64, null), 12);
	test::eq(fold_value(DIV, 3, 10, INT, 64, null), 3);
	test::eq(fold_value(MOD, 3, 10, INT, 64, null), 1);
	test::eq(fold_value(SHL, 3, 1, INT, 64, null), 8);
	test::eq(fold_value(SHR, 2, 16, INT, 64, null), 4);
	test::eq(fold_value(AND, 12, 10, INT, 64, null), 8);
	test::eq(fold_value(OR, 12, 10, INT, 64, null), 14);
	test::eq(fold_value(XOR, 12, 10, INT, 64, null), 6);
	test::eq(fold_value(NOT, 0, 0, INT, 64, null), -1);
	test::eq(fold_value(INV, 0, 0, INT, 64, null), 1);
	test::eq(fold_value(INV, 1, 0, INT, 64, null), 0);
	test::eq(fold_value(GT, 3, 10, INT, 64, null), 1);
	test::eq(fold_value(LE, 3, 10, INT, 64, null), 0);
	test::eq(fold_value(MIN, 3, 10, INT, 64, null), 3);
	test::eq(fold_value(MAX, 3, 10, INT, 64, null), 10);
}

fn void folding_follows_the_word_size() @test
{
	test::eq(fold_value(PLUS, 1, 2147483647, INT, 32, null), -2147483648);
	test::eq(fold_value(PLUS, 1, 2147483647, INT, 64, null), 2147483648);
	test::eq(fold_value(DIV, 2, -1, UINT, 32, null), 2147483647);
	test::eq(fold_value(SHR, 1, -2, UINT, 32, null), 2147483647);
	test::eq(fold_value(SHL, 33, 1, INT, 32, null), 2);
	test::eq(fold_value(NOT, 5, 0, INT, 32, null), -6);
	test::@check(!foldable(DIV, 0, INT, 64), "division by zero is not folded");
	test::@check(!foldable(MOD, 4294967296, INT, 32), "a divisor that wraps to zero is not folded");
	test::@check(foldable(PLUS, 0, INT, 64), "addition always folds");
}

fn void wrapping_and_literals() @test
{
	test::eq(wrap(4294967295, 32), -1);
	test::eq(wrap(4294967295, 64), 4294967295);
	test::eq(wrap(-1, 16), -1);
	test::@check(unsigned_mask(32) == 4294967295ul, "32-bit mask");
	test::@check(unsigned_mask(64) == ~0ul, "64-bit mask");
	test::eq(literal(INT, 7, 64), "7");
	test::eq(literal(INT, 4294967295, 32), "-1");
	test::eq(literal(BOOL, 5, 64), "true");
	test::eq(literal(BOOL, 0, 64), "false");
	test::eq(literal(PTR, 0, 64), "null");
	test::eq(literal(PTR, 4096, 32), "inttoptr (i32 4096 to ptr)");
}

fn void known_cells_are_normalized() @test
{
	Cell flag = known_cell(BOOL, 7, null, 64);
	test::eq(flag.value, 1);
	test::@check(flag.known, "known");
	test::eq(flag.ir, "true");
	Cell number = known_cell(INT, 255, null, 8);
	test::eq(number.value, -1);
}

fn void stack_shuffles() @test
{
	Stack stack = stack_of(INT, PTR);
	apply(&stack, DUP, null, 64);
	test::eq(shape(&stack), "int ptr ptr");
	apply(&stack, SWAP, null, 64);
	test::eq(shape(&stack), "int ptr ptr");
	apply(&stack, DROP, null, 64);
	test::eq(shape(&stack), "int ptr");
	apply(&stack, SWAP, null, 64);
	test::eq(shape(&stack), "ptr int");
	apply(&stack, OVER, null, 64);
	test::eq(shape(&stack), "ptr int ptr");
}

fn void rot_and_swap2_keep_values() @test
{
	Stack stack = stack_of(INT, PTR, BOOL);
	apply(&stack, ROT, null, 64);
	test::eq(describe_stack(&stack), "ptr bool int");
	test::eq(stack[0].value, 2);
	test::eq(stack[2].value, 1);
	Stack four = stack_of(INT, PTR, BOOL, INT);
	apply(&four, SWAP2, null, 64);
	test::eq(describe_stack(&four), "bool int int ptr");
}

fn void casts_retype_known_values() @test
{
	Stack stack = known_stack(INT, 5);
	apply(&stack, CAST, null, 64, null, PTR);
	test::eq(describe_stack(&stack), "ptr");
	test::eq(stack[0].value, 5);
	test::eq(stack[0].ir, "inttoptr (i64 5 to ptr)");
	apply(&stack, CAST, null, 64, null, BOOL);
	test::eq(describe_stack(&stack), "bool");
	test::eq(stack[0].value, 1);
	apply(&stack, CAST, null, 64, null, INT);
	test::eq(describe_stack(&stack), "int");
	test::eq(stack[0].ir, "1");
}

fn void shuffles_keep_cell_names() @test
{
	Stack stack = stack_of(INT, PTR, BOOL);
	apply(&stack, ROT, null, 64);
	test::eq(stack[0].ir, "%v1");
	test::eq(stack[1].ir, "%v2");
	test::eq(stack[2].ir, "%v0");
}

fn void known_operands_fold() @test
{
	Stack stack = known_stack(INT, 1, 2);
	apply(&stack, PLUS, null, 64);
	test::eq(stack.len(), 1);
	test::eq(stack[0].value, 3);
	test::@check(stack[0].known, "folded");
	test::eq(stack[0].ir, "3");
	Stack compared = known_stack(INT, 1, 2);
	apply(&compared, LT, null, 64);
	test::eq(describe_stack(&compared), "bool");
	test::eq(compared[0].value, 1);
	test::eq(compared[0].ir, "true");
	Stack wrapped = known_stack(INT, 2147483647, 1);
	apply(&wrapped, PLUS, null, 32);
	test::eq(wrapped[0].value, -2147483648);
}

fn void integer_widths_are_distinct_types() @test
{
	test::eq(int_type(32, true, 64), INT32);
	test::eq(int_type(64, true, 64), INT);
	test::eq(int_type(32, false, 32), UINT);
	test::eq(int_type(64, false, 32), UINT64);
	test::eq(UINT8.label(), "uint8");
	test::eq(UINT64.bytes(4), 8);
}

fn void conversions_widen_or_fit() @test
{
	test::@check(widens(INT8, INT32, 64), "int8 to int32");
	test::@check(widens(UINT8, INT16, 64), "uint8 to int16");
	test::@check(!widens(INT8, UINT32, 64), "int8 to uint32");
	test::@check(!widens(INT32, INT8, 64), "int32 to int8");
	test::@check(!widens(UINT32, INT32, 64), "uint32 to int32");
	Cell small = known_cell(INT, 200, null, 64);
	test::@check(convertible(small, UINT8, 64), "a known value that fits");
	test::@check(!convertible(small, INT8, 64), "a known value that does not fit");
	test::@check(convertible({ PTR, 0, false, null, "%p", {} }, pointer_to(INT), 64), "ptr to ptr T");
	test::@check(!convertible({ pointer_to(INT), 0, false, null, "%p", {} }, pointer_to(BOOL), 64), "ptr T to ptr U");
}

fn void unsigned_operations_follow_the_type() @test
{
	test::eq(fold_value(DIV, 2, -1, UINT8, 64, null), 127);
	test::eq(fold_value(SHR, 1, -1, INT8, 64, null), -1);
	test::eq(fold_value(LT, 1, -1, UINT8, 64, null), 0);
	test::eq(fold_value(LT, 1, -1, INT8, 64, null), 1);
	test::eq(normalize(UINT8, -1, 64), 255);
	test::eq(normalize(INT8, 255, 64), -1);
}

fn void literals_pick_int_or_uint() @test
{
	test::eq(literal_type(5, null, 32), INT);
	test::eq(literal_type(4294967295, null, 32), UINT);
	test::eq(literal_type(4294967295, null, 64), INT);
}

fn void nominal_types_follow_their_source() @test
{
	DataType meters = nominal_of(INT, "Meters");
	DataType flag = nominal_of(BOOL, "Flag");
	DataType handle = nominal_of(PTR, "Handle");
	test::eq(meters.label(), "Meters");
	test::eq(meters.base(), INT);
	test::eq(meters.bytes(8), 8);
	test::eq(result_type(PLUS, meters, meters)!!, meters);
	test::eq(result_type(LT, meters, meters)!!, BOOL);
	test::eq(result_type(SHL, INT, meters)!!, meters);
	test::eq(result_type(AND, flag, flag)!!, flag);
	test::eq(result_type(EQ, handle, handle)!!, BOOL);
	test::@check(!@ok(result_type(PLUS, meters, INT)), "nominal + source");
	test::@check(!@ok(result_type(PLUS, meters, nominal_of(INT, "Other"))), "two nominal types");
	test::@check(!@ok(result_type(PLUS, handle, handle)), "pointer arithmetic");
	test::@check(!convertible(known_cell(INT, 1, null, 64), meters, 64), "literals need a cast");
	test::eq(known_cell(nominal_of(INT8, "Small"), 200, null, 64).value, -56);
}

fn void str_is_a_struct_of_the_length_and_the_bytes() @test
{
	Program program = parse_text("sizeof str offsetof str data", "linux-x86");
	test::eq(program.ops[0].operand, 8);
	test::eq(program.ops[1].operand, 4);
}

fn void float_literals_have_a_point_or_an_exponent() @test
{
	test::eq(as_double(parse_real("1.5")!!), 1.5);
	test::eq(as_double(parse_real("1e-3")!!), 0.001);
	test::eq(as_double(parse_real("5E4")!!), 50000.0);
	test::eq(as_double(parse_real("-2.5")!!), -2.5);
	test::eq(parse_real("+inf")!!, (long)0x7FF0000000000000);
	test::eq(parse_real("-inf")!!, (long)0xFFF0000000000000);
	test::@check(!@ok(parse_real("15")), "an integer");
	test::@check(!@ok(parse_real(".5")), "no digit before the point");
	test::@check(!@ok(parse_real("1.")), "no digit after the point");
	test::@check(!@ok(parse_real("1e")), "no exponent digit");
	test::@check(!@ok(parse_real("inf")), "inf needs a sign");
}

fn void float_types_combine_and_convert() @test
{
	test::eq(result_type(PLUS, FLOAT32, FLOAT64)!!, FLOAT64);
	test::eq(result_type(MUL, INT, FLOAT32)!!, FLOAT32);
	test::eq(result_type(LT, FLOAT64, UINT8)!!, BOOL);
	test::@check(!@ok(result_type(MOD, FLOAT64, FLOAT64)), "remainder");
	test::@check(!@ok(result_type(AND, FLOAT64, FLOAT64)), "bits");
	test::@check(!@ok(result_type(SHL, INT, FLOAT64)), "shift");
	test::@check(!@ok(result_type(NOT, FLOAT64, INT)), "not");
	test::@check(!@ok(result_type(PLUS, FLOAT64, BOOL)), "bool");
	Cell small = known_cell(FLOAT64, as_bits(1.5), null, 64);
	Cell large = known_cell(FLOAT64, as_bits(1e300), null, 64);
	test::@check(convertible(small, FLOAT32, 64), "a known float that fits");
	test::@check(!convertible(large, FLOAT32, 64), "a known float that does not fit");
	test::@check(!convertible({ FLOAT64, 0, false, null, "%x", {} }, FLOAT32, 64), "an unknown float");
	test::@check(convertible({ FLOAT32, 0, false, null, "%x", {} }, FLOAT64, 64), "float32 to float64");
	test::@check(!convertible(known_cell(INT, 1, null, 64), FLOAT64, 64), "int to float");
}

fn void float_values_are_rounded_and_saturated() @test
{
	test::eq(as_double(normalize(FLOAT32, as_bits(0.1), 64)), (double)(float)0.1);
	test::eq(saturate(300.7, UINT8, 64), 255);
	test::eq(saturate(-4.0, UINT8, 64), 0);
	test::eq(saturate(-300.0, INT8, 64), -128);
	test::eq(saturate(1e30, INT, 64), (long)0x7FFFFFFFFFFFFFFF);
	test::eq(saturate(0.0 / (double)(long)0, INT, 64), 0);
	test::eq(fold_float(DIV, 0.0, 1.0, FLOAT64, 64, null), as_bits(1.0 / 0.0));
	test::eq(fold_float(LT, 1.0, as_double((long)0x7FF8000000000000), FLOAT64, 64, null), 0);
	test::eq(as_double(fold_float(MAX, 2.0, as_double((long)0x7FF8000000000000), FLOAT64, 64, null)), 2.0);
	test::eq(known_cell(FLOAT64, as_bits(1.5), null, 64).ir, "0x3ff8000000000000");
}

fn void enums_compare_and_flags_combine() @test
{
	DataType color = enum_of(UINT8, "Color", false);
	DataType mode = enum_of(UINT8, "Mode", true);
	test::eq(result_type(EQ, color, color)!!, BOOL);
	test::eq(result_type(LT, color, color)!!, BOOL);
	test::@check(!@ok(result_type(PLUS, color, color)), "enum arithmetic");
	test::@check(!@ok(result_type(AND, color, color)), "enum bits");
	test::@check(!@ok(result_type(EQ, color, mode)), "two enums");
	test::eq(result_type(PLUS, mode, mode)!!, mode);
	test::eq(result_type(MINUS, mode, mode)!!, mode);
	test::eq(result_type(AND, mode, mode)!!, mode);
	test::eq(result_type(NOT, mode, INT)!!, mode);
	test::@check(!@ok(result_type(MUL, mode, mode)), "flag product");
	test::@check(!@ok(result_type(SHL, UINT8, mode)), "flag shift");
	test::eq(mode.base(), UINT8);
}

fn void enumerators_skip_the_values_taken() @test
{
	EnumState state;
	state.used.push(0);
	state.used.push(1);
	state.has_previous = true;
	state.previous = 255;
	test::eq((long)state.automatic(8, false)!!, 2);
	EnumState flags;
	flags.used.push(1);
	flags.used.push(2);
	flags.used.push(8);
	flags.has_previous = true;
	flags.previous = 8;
	test::eq((long)flags.automatic(8, true)!!, 16);
	flags.previous = 128;
	test::eq((long)flags.automatic(8, true)!!, 4);
	for (ulong bit = 0; bit < 8; bit++) flags.used.push(1UL << bit);
	test::@check(!@ok(flags.automatic(8, true)), "no power of two is left");
}
