module thrust;

fn String op_label(Op* op)
{
	switch (op.kind)
	{
		case INTRINSIC: return op.intrinsic.word;
		case PUSH:      return string::tformat("%d", op.operand);
		case PUSH_STR: case PUSH_CSTR: return op.text.treplace("\\", "\\\\").treplace("\"", "\\\"").treplace("\n", "\\n");
		case FUNCTION: case CALL: case PUSH_FN: return op.function.name;
		default:        return op.kind.label;
	}
}

fn String flow_graph(Program* program)
{
	DString dot;
	dot.init(tmem);
	dot.append("digraph Program {\n");
	foreach (ip, &op : program.ops)
	{
		dot.appendf("    Node_%d [label=\"%s\"];\n", ip, op_label(op));
		switch (op.kind)
		{
			case ELIF: case ELSE: case END:
				dot.appendf("    Node_%d -> Node_%d;\n", ip, op.operand);
			case DO:
				dot.appendf("    Node_%d -> Node_%d [label=true];\n", ip, ip + 1);
				dot.appendf("    Node_%d -> Node_%d [label=false style=dashed];\n", ip, op.operand);
			case CALL:
				if (!op.function.external) dot.appendf("    Node_%d -> Node_%d;\n", ip, op.function.addr);
				dot.appendf("    Node_%d -> Node_%d;\n", ip, ip + 1);
			case FUNCALL:
				foreach (&target : program.ops) if (target.kind == PUSH_FN && !target.function.external) dot.appendf("    Node_%d -> Node_%d [label=indirect style=dotted];\n", ip, target.function.addr);
				dot.appendf("    Node_%d -> Node_%d;\n", ip, ip + 1);
			case RETURN:
				break;
			default:
				dot.appendf("    Node_%d -> Node_%d;\n", ip, ip + 1);
		}
	}
	dot.appendf("    Node_%d [label=halt];\n}\n", program.ops.len());
	return dot.str_view();
}
