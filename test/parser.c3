module thrust;

fn sz count_ops(Program* program, OpKind kind)
{
	sz total;
	foreach (op : program.ops) if (op.kind == kind) total++;
	return total;
}

fn sz find_op(Program* program, OpKind kind, sz nth = 0)
{
	foreach (ip, op : program.ops) if (op.kind == kind && nth-- == 0) return ip;
	return NO_ADDR;
}

fn void literals_and_words_become_ops() @test
{
	Program program = parse_text("1 'a' \"hi\" \"cs\"C true false null + dup");
	test::eq(program.ops.len(), 9);
	test::eq(program.ops[0].kind, OpKind.PUSH);
	test::eq(program.ops[1].operand, 'a');
	test::eq(program.ops[2].kind, OpKind.PUSH_STR);
	test::eq(program.ops[2].text, "hi");
	test::eq(program.ops[3].kind, OpKind.PUSH_CSTR);
	test::eq(program.ops[4].type, BOOL);
	test::eq(program.ops[4].operand, 1);
	test::eq(program.ops[5].operand, 0);
	test::eq(program.ops[6].type, PTR);
	test::eq(program.ops[7].intrinsic, Intrinsic.PLUS);
	test::eq(program.ops[8].intrinsic, Intrinsic.DUP);
}

fn void here_is_lowered_to_a_string() @test
{
	Program program = parse_text("\n  !?!");
	test::eq(program.ops[0].kind, OpKind.PUSH_STR);
	test::eq(program.ops[0].text, "t.thrt:2:3");
}

fn void constants_are_folded() @test
{
	Program program = parse_text("const A 2 3 + end const B A 4 * end const T true false | end A B T");
	test::eq(program.ops.len(), 3);
	test::eq(program.ops[0].operand, 5);
	test::eq(program.ops[1].operand, 20);
	test::eq(program.ops[2].type, BOOL);
	test::eq(program.ops[2].operand, 1);
}

fn void offset_and_reset_enumerate() @test
{
	Program program = parse_text("const A 1 offset end const B 4 offset end const C 1 offset end const D reset end A B C D");
	test::eq(program.ops[0].operand, 0);
	test::eq(program.ops[1].operand, 1);
	test::eq(program.ops[2].operand, 5);
	test::eq(program.ops[3].operand, 6);
}

fn void structs_aliases_and_sizes() @test
{
	Program program = parse_text(
		"struct Inner int a bool b end struct Outer Inner i ptr p end alias Outer as Alias alias int as Number "
		"sizeof int sizeof bool sizeof Inner sizeof Outer sizeof Alias sizeof Number "
		"offsetof Outer i.b offsetof Outer p offsetof Alias p");
	long[] expected = { 8, 1, 16, 24, 24, 8, 8, 16, 16 };
	test::eq(program.ops.len(), expected.len);
	foreach (i, value : expected) test::eq(program.ops[i].operand, value);
}

fn void sizes_follow_the_word_size() @test
{
	Program program = parse_text("struct P int a bool b ptr c end sizeof int sizeof ptr sizeof bool sizeof P offsetof P c", "linux-x86");
	long[] expected = { 4, 4, 1, 12, 8 };
	foreach (i, value : expected) test::eq(program.ops[i].operand, value);
	test::eq(program.word, 4);
	test::eq(parse_text("sizeof int", "elf-avr").ops[0].operand, 2);
}

fn void memories_get_consecutive_offsets() @test
{
	Program program = parse_text("alloc any a 8 end alloc any b 3 4 * end a b");
	test::eq(program.memory, 20);
	test::eq(program.ops[0].kind, OpKind.PUSH_MEM);
	test::eq(program.ops[0].operand, 0);
	test::eq(program.ops[1].operand, 8);
}

fn void static_assertions_pass_silently() @test
{
	Program program = parse_text("static_assert \"ok\" 1 2 < end static_assert \"size\" sizeof ptr 8 = end");
	test::eq(program.ops.len(), 0);
}

fn void macros_expand_with_nesting() @test
{
	Program program = parse_text("define two 1 1 + end define four two two end define blocks if true go 1 end end four blocks");
	test::eq(program.ops.len(), 11);
	test::eq(program.ops[0].token.depth, 2);
	test::eq(program.ops[0].token.from.text, "two");
	test::eq(count_ops(&program, OpKind.DO), 1);
}

fn void functions_open_a_frame() @test
{
	Program program = parse_text("define .int .64 end fn add int a int b -> int as a b end");
	sz frame = find_op(&program, OpKind.FRAME);
	test::eq(program.ops[frame - 1].kind, OpKind.FUNCTION);
	test::eq(program.ops[frame].operand, 0);
	test::eq(program.ops[frame + 1].kind, OpKind.BIND);
	test::eq(program.ops[program.ops.len() - 1].kind, OpKind.RETURN);
	Function* function = program.find("add");
	test::eq(function.addr, frame);
	test::eq(function.signature.ins.len(), 2);
	test::eq(function.signature.outs[0], INT);
}

fn void externs_have_no_body() @test
{
	Program program = parse_text("extern puts int len ptr s -> int end fn main -> int as 1 2 puts end");
	test::@check(program.find("puts").external, "puts is external");
	test::eq(count_ops(&program, OpKind.CALL), 1);
	test::eq(program.ops[find_op(&program, OpKind.CALL)].function.name, "puts");
}

fn void if_jumps_land_after_the_block() @test
{
	Program program = parse_text("fn f as true if true go 1 _ end end");
	sz go = find_op(&program, OpKind.DO);
	sz end = find_op(&program, OpKind.END);
	test::eq(program.ops[go].operand, end + 1);
	test::eq(program.ops[end].operand, end + 1);
}

fn void elif_and_else_chain_to_the_end() @test
{
	Program program = parse_text("fn f as if true go 1 _ elif true go 2 _ elif true go 3 _ else 4 _ end end");
	sz end = find_op(&program, OpKind.END);
	test::eq(count_ops(&program, OpKind.ELIF), 2);
	foreach (ip, op : program.ops)
	{
		if (op.kind == OpKind.ELIF || op.kind == OpKind.ELSE) test::eq(op.operand, end + 1);
	}
	sz first_go = find_op(&program, OpKind.DO);
	test::eq(program.ops[first_go].operand, find_op(&program, OpKind.ELIF) + 1);
	sz last_go = find_op(&program, OpKind.DO, 2);
	test::eq(program.ops[last_go].operand, find_op(&program, OpKind.ELSE) + 1);
}

fn void while_loops_back() @test
{
	Program program = parse_text("fn f as during true go 1 _ end end");
	sz loop = find_op(&program, OpKind.WHILE);
	sz go = find_op(&program, OpKind.DO);
	sz end = find_op(&program, OpKind.END);
	test::eq(program.ops[end].operand, loop);
	test::eq(program.ops[go].operand, end + 1);
}

fn void let_binds_then_drops() @test
{
	Program program = parse_text("fn f as 1 2 3 let int a any b ptr c in c b a end end");
	sz first = find_op(&program, OpKind.BIND);
	sz last = find_op(&program, OpKind.BIND, 2);
	test::eq(count_ops(&program, OpKind.BIND), 3);
	test::eq(program.ops[first].depth, 2);
	test::eq(program.ops[last].depth, 0);
	test::eq(program.ops[first].count, 1);
	test::eq(program.ops[first].text, "a");
	test::@check(program.ops[find_op(&program, OpKind.BIND, 1)].symbol == null, "any has no declared type");
	test::eq(program.ops[last].symbol.name, "ptr");
	test::eq(count_ops(&program, OpKind.PUSH_BINDING), 3);
	test::eq(program.ops[find_op(&program, OpKind.PUSH_BINDING)].operand, program.ops[last].operand);
	sz drops;
	foreach (op : program.ops) if (op.kind == OpKind.INTRINSIC && op.intrinsic == Intrinsic.DROP) drops++;
	test::eq(drops, 3);
	test::eq(program.ops[find_op(&program, OpKind.FRAME)].operand, 0);
}

fn void peek_keeps_the_stack() @test
{
	Program program = parse_text("fn f as 1 2 peek any a any b in a b end _ _ end");
	test::eq(count_ops(&program, OpKind.BIND), 2);
	test::eq(count_ops(&program, OpKind.INTRINSIC), 2);
}

fn void bindings_shadow_and_restore() @test
{
	Program program = parse_text("fn f as 1 2 let int x in x 3 let int x in x end x end end");
	sz first = find_op(&program, OpKind.PUSH_BINDING, 0);
	sz second = find_op(&program, OpKind.PUSH_BINDING, 1);
	sz third = find_op(&program, OpKind.PUSH_BINDING, 2);
	test::@check(program.ops[first].operand != program.ops[second].operand, "inner binding is a different binding");
	test::eq(program.ops[first].operand, program.ops[third].operand);
}

fn void struct_bindings_take_all_members() @test
{
	Program program = parse_text("struct P int x int y end struct L P a P b end fn f as 1 2 3 4 5 let int n L l in l l.b l.a.y n end end");
	sz first = find_op(&program, OpKind.BIND);
	sz second = find_op(&program, OpKind.BIND, 1);
	test::eq(program.ops[first].count, 1);
	test::eq(program.ops[first].depth, 4);
	test::eq(program.ops[second].count, 4);
	test::eq(program.ops[second].depth, 0);
	test::eq(program.ops[second].symbol.name, "L");
	sz whole = find_op(&program, OpKind.PUSH_BINDING, 0);
	test::eq(program.ops[whole].depth, 0);
	test::eq(program.ops[whole].count, 4);
	test::eq(program.ops[whole + 1].depth, 2);
	test::eq(program.ops[whole + 1].count, 2);
	test::eq(program.ops[whole + 2].depth, 1);
	test::eq(program.ops[whole + 2].count, 1);
	sz drops;
	foreach (op : program.ops) if (op.kind == OpKind.INTRINSIC && op.intrinsic == Intrinsic.DROP) drops++;
	test::eq(drops, 5);
}

fn void typeis_emits_a_query() @test
{
	Program program = parse_text("define .int .64 end const C 1 end alloc any m 4 end struct P int x end define .P .int end fn f P p -> as let any a in istype p P istype a int istype C int istype m ptr end _ _ _ _ end");
	sz first = find_op(&program, OpKind.TYPEIS, 0);
	test::eq(count_ops(&program, OpKind.TYPEIS), 4);
	test::eq(program.ops[first].symbol.name, "P");
	test::eq(program.ops[first].subject.name, "P");
	test::eq(program.ops[first + 1].symbol.name, "int");
	test::@check(program.ops[first + 1].subject == null, "any is decided while lowering");
	test::@check(program.ops[first + 1].operand != NO_ADDR, "any keeps its binding");
	test::eq(program.ops[first + 2].subject.name, "int");
	test::eq(program.ops[first + 3].subject.name, "ptr");
}

fn void static_assert_checks_types_while_parsing() @test
{
	Program program = parse_text("define .int .64 end const C 1 end alloc any m 4 end struct P int x end define .P .int end static_assert \"c\" istype C int end static_assert \"m\" istype m ptr end fn f P p int n -> as static_assert \"p\" istype p P end static_assert \"n\" istype n int end 1 let int b in static_assert \"b\" istype b int end end end");
	test::eq(program.ops.len(), 13);
	test::eq(count_ops(&program, OpKind.TYPEIS), 0);
}

fn void static_assert_on_any_waits_for_lowering() @test
{
	Program program = parse_text("fn f as 1 let any a in static_assert \"a\" istype a int 1 1 = & end end end");
	test::eq(count_ops(&program, OpKind.STATIC_ASSERT), 1);
	Op* op = &program.ops[find_op(&program, OpKind.STATIC_ASSERT)];
	test::eq(op.text, "a");
	test::eq(op.steps.len, 5);
	test::eq(op.steps[0].kind, StepKind.QUERY);
	test::eq(op.steps[1].kind, StepKind.VALUE);
	test::eq(op.steps[3].kind, StepKind.APPLY);
	test::eq(op.steps[4].intrinsic, Intrinsic.AND);
	Program typed = parse_text("fn f as 1 let int a in static_assert \"a\" istype a int end end end");
	test::eq(count_ops(&typed, OpKind.STATIC_ASSERT), 0);
	Program outside = parse_text("const C 1 end static_assert \"c\" istype C int end");
	test::eq(outside.ops.len(), 0);
}

fn void parameters_and_locals_are_tracked_for_debugging() @test
{
	Program program = parse_text("define .int .64 end alloc any g 12 end fn f int a -> as addrof a _ alloc any l 4 end end");
	test::eq(program.globals.len(), 1);
	test::eq(program.globals[0].name, "g");
	test::eq(program.globals[0].size, 12);
	Function* f = program.find("f");
	test::eq(f.locals.len(), 2);
	test::eq(f.locals[0].name, "a");
	test::eq(f.locals[0].type.name, "int");
	test::eq(f.locals[1].offset, 8);
	test::@check(f.locals[1].type == null, "alloc any has no declared type");
	test::eq(f.last, program.ops.len() - 1);
}

fn void constants_are_recorded() @test
{
	Program program = parse_text("const A 2 3 + end const B true end");
	test::eq(program.constants.len(), 2);
	test::eq(program.constants[0].value, 5);
	test::eq(program.constants[1].type, BOOL);
}

fn void return_inside_a_function() @test
{
	Program program = parse_text("fn f as ret end");
	test::eq(count_ops(&program, OpKind.RETURN), 2);
}

fn void typed_pointers_nest_and_are_interned() @test
{
	Program program = parse_text("alloc ptr ptr int p end alloc ptr ptr int q end");
	test::eq(program.globals.len(), 2);
	test::eq(program.globals[0].type.members[0].type, program.globals[1].type.members[0].type);
	test::eq(program.globals[0].type.members[0].type.label(), "ptr ptr int");
}

fn void alloc_counts_elements() @test
{
	Program program = parse_text("alloc int16 a 3 end alloc int64 b end alloc any c 5 end alloc int32 d end");
	test::eq(program.globals[0].size, 6);
	test::eq(program.globals[1].offset, 8);
	test::eq(program.globals[2].offset, 16);
	test::eq(program.globals[3].offset, 24);
	test::eq(program.memory, 28);
}

fn void structs_are_aligned_and_packed() @test
{
	Program program = parse_text("struct A int8 a int64 b int16 c end\n#pragma pack 2\nstruct B int8 a int64 b int16 c end\n#pragma pack\nstruct C int8 a int32 b end sizeof A alignof A sizeof B alignof B sizeof C offsetof C b");
	long[] expected = { 24, 8, 12, 2, 5, 1 };
	test::eq(program.ops.len(), expected.len);
	foreach (i, value : expected) test::eq(program.ops[i].operand, value);
}

fn void parameters_are_copied_only_for_addrof() @test
{
	Program program = parse_text("fn f int a int b -> as addrof b _ end");
	Op* first = &program.ops[find_op(&program, OpKind.SPILL)];
	test::eq(first.operand, NO_ADDR);
	test::eq(program.ops[find_op(&program, OpKind.SPILL) + 2].operand, 0);
	test::eq(program.ops[find_op(&program, OpKind.FRAME)].operand, 8);
}

fn void operators_are_registered_as_functions() @test
{
	Program program = parse_text("type int as Meters operator + Meters a bool b -> Meters as a end");
	test::eq(program.operators.len(), 1);
	test::eq(program.operators[0].function.name, "operator.add.Meters.bool");
	test::eq(program.operators[0].cells, 2);
	test::@check(program.operators[0].function.internal, "operators are internal");
	test::@check(!program.operators[0].strict, "not strict");
}

fn void accessor_sugar_rewrites_to_the_operators() @test
{
	Program program = parse_text("struct P int x int y end ,int .P ,P.y .P.x");
	test::eq(program.ops[0].kind, OpKind.EXPECT);
	test::eq(program.ops[1].intrinsic, Intrinsic.LOAD_T);
	test::eq(program.ops[3].intrinsic, Intrinsic.STORE_T);
	test::eq(program.ops[4].kind, OpKind.EXPECT);
	test::eq(program.ops[5].kind, OpKind.MEMBER);
	test::eq(program.ops[5].operand, 8);
	test::eq(program.ops[7].kind, OpKind.MEMBER_ADDR);
	test::eq(program.ops[8].intrinsic, Intrinsic.STORE_T);
}

fn void words_of_the_user_come_before_the_sugar() @test
{
	Program program = parse_text("define ,int 7 end ,int");
	test::eq(program.ops.len(), 1);
	test::eq(program.ops[0].kind, OpKind.PUSH);
}

fn void function_types_are_interned_by_their_cells() @test
{
	Program program = parse_text("alloc fn int -> int end a end alloc fn int -> int end b end alloc fn int end c end");
	DataType first = program.globals[0].type.members[0].type;
	test::eq(first.label(), "fn int -> int end");
	test::eq(first, program.globals[1].type.members[0].type);
	test::@check(first != program.globals[2].type.members[0].type, "another signature");
	test::eq(program.globals[2].type.members[0].type.label(), "fn int end");
}

fn void function_types_flatten_structs() @test
{
	Program program = parse_text("struct P int x int y end alloc fn P -> P end f end alloc fn int int -> int int end g end");
	test::eq(program.globals[0].type.members[0].type, program.globals[1].type.members[0].type);
}

fn void addrof_of_a_function_has_its_function_type() @test
{
	Program program = parse_text("fn f int a -> int as a end fn g as addrof f _ end");
	Op* push = &program.ops[find_op(&program, OpKind.PUSH_FN)];
	test::eq(push.type.label(), "fn int -> int end");
	test::eq(push.function.name, "f");
}

fn void funcall_edges_reach_the_functions_whose_address_is_taken() @test
{
	Program program = parse_text("fn f as end fn g as addrof f funcall end");
	String graph = flow_graph(&program);
	test::@check(graph.contains("[label=indirect style=dotted]"), "an indirect edge");
}

fn void allocs_of_several_elements_are_views() @test
{
	Program program = parse_text("alloc int one end alloc int many 3 end fn f as one _ many _ _ many.len _ end");
	sz first = find_op(&program, OpKind.PUSH_MEM, 0);
	test::eq(program.ops[first].type.label(), "ptr int");
	test::eq(program.ops[first + 2].kind, OpKind.PUSH);
	test::eq(program.ops[first + 2].operand, 3);
	test::eq(program.ops[first + 3].type.label(), "ptr int");
}

fn void array_members_are_flattened() @test
{
	Program program = parse_text("struct G alloc int16 cells 3 end int8 tag end union U int64 a alloc int8 b 12 end end sizeof G offsetof G tag sizeof U alignof U");
	long[] expected = { 8, 6, 16, 8 };
	foreach (i, value : expected) test::eq(program.ops[i].operand, value);
}

fn void ranges_follow_python() @test
{
	Program program = parse_text("alloc int a 6 end fn f as a.range [ 1 : -1 : 2 ] _ _ a.range [ : : -2 ] _ _ _ a.* _ _ _ _ _ _ end");
	long[] odd = { 1, 3 };
	long[] reversed = { 5, 3, 1 };
	test::eq(program.ops[find_op(&program, OpKind.RANGE, 0)].indices, odd);
	test::eq(program.ops[find_op(&program, OpKind.RANGE, 1)].indices, reversed);
	test::eq(program.ops[find_op(&program, OpKind.RANGE, 2)].indices.len, 6);
}
