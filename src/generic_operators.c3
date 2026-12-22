module thrust;
import std::collections;

<*
 `operator[T] <symbol> …`, from its signature: `generic` has its type parameters.
*>
fn void Parser.generic_operator(&self, Generic* generic, Token* symbol, Intrinsic op, bool strict)
{
	self.reject_pragmas(&generic.pending, generic.keyword, false, true);
	generic.name = symbol;
	if (!self.generic_words(generic)) fail(symbol, SIGNATURE_SYNTAX, "the generic operator `%s` has no `as` between its signature and its body", symbol.text);
	generic.names = self.save_names();
	generic.full = string::tformat("operator.%s", op.mangled());
	GenericOperator operator = { .generic = generic, .op = op, .strict = strict || op == STORE_T || op == AT };
	operator.operands = self.operand_patterns(generic);
	check_operands(symbol, op, operator.operands.len());
	if (op == STORE_T && !strict) bad_accessor(symbol, "the operator `.` must be `strict`");
	bool named;
	foreach (operand : operator.operands) if (operand.contains("[")) named = true;
	if (!named) bad_operator_parameters(symbol, string::tformat("no operand of the generic operator `%s` is a generic struct or union", symbol.text));
	foreach (parameter : generic.parameters)
	{
		bool given;
		foreach (operand : operator.operands) if (names_parameter(operand, parameter.text)) given = true;
		if (!given) bad_operator_parameters(parameter, string::tformat("no operand of the operator `%s` gives the type parameter `%s`", symbol.text, parameter.text));
	}
	self.generic_operators.push(operator);
}

fn void bad_operator_parameters(Token* token, String message) @noreturn
{
	report(token, OPERATOR_PARAMETERS, "%s", message);
	help("the types come from the operands: name them in a generic struct or union, as in `operator[T] = Box[T] a Box[T] b -> bool as`");
	abort_compilation();
}

fn bool names_parameter(String text, String parameter)
{
	sz start;
	for (sz i = 0; i <= text.len; i++)
	{
		if (i < text.len && (text[i].is_alnum() || text[i] == '_' || text[i] == ':')) continue;
		if (text[start:i - start] == parameter) return true;
		start = i + 1;
	}
	return false;
}

<*
 The types of the parameters in the signature of `generic`, each one written as between brackets.
*>
fn List{String} Parser.operand_patterns(&self, Generic* generic)
{
	List{String} patterns;
	patterns.tinit();
	Token*[] words = generic.words.array_view()[:generic.body - 1];
	sz i;
	while (i < words.len && words[i].kind == WORD || (i < words.len && words[i].kind == KEYWORD && words[i].keyword == FUNCTION))
	{
		DString text;
		text.tinit();
		int open;
		while (words[i].text == "array" || (words[i].text == "ptr" && i + 1 < words.len && self.starts_type(generic, words[i + 1])))
		{
			text.appendf("%s(", words[i].text);
			open++;
			if (++i == words.len) return patterns;
		}
		if (words[i].kind == KEYWORD)
		{
			// A function type gives no type.
			text.clear();
			open = 0;
			for (int depth = 0; i < words.len; i++)
			{
				if (words[i].kind != KEYWORD) continue;
				if (words[i].keyword == FUNCTION) depth++;
				if (words[i].keyword == END && --depth == 0) break;
			}
			i++;
		}
		else
		{
			int depth;
			do
			{
				foreach (c : words[i].text)
				{
					if (c == '[') depth++;
					if (c == ']') depth--;
				}
				text.append(words[i].text);
				if (depth > 0) text.append_char(' ');
				i++;
			}
			while (depth > 0 && i < words.len);
		}
		for (int n = 0; n < open; n++) text.append_char(')');
		patterns.push(text.str_view());
		// The name.
		i++;
	}
	return patterns;
}

<*
 Whether `token` after `ptr` is the type that it points to, and not the name of a parameter of type `ptr`.
*>
fn bool Parser.starts_type(&self, Generic* generic, Token* token)
{
	if (token.kind == KEYWORD) return token.keyword == FUNCTION;
	if (token.text == "array" || self.names_generic_type(token.text)) return true;
	foreach (parameter : generic.parameters) if (parameter.text == token.text) return true;
	Symbol*? type = self.lookup_type(token.text);
	return @ok(type) && type!!.kind == TYPE;
}

<*
 Finds the parameters of `generic` that the type written `text` names, when it is the type, or the constant,
 `actual`. A type of another form gives nothing: the signature is compared once the types are found.
*>
fn void Parser.deduce(&self, Generic* generic, String text, Symbol* actual, Symbol*[] found)
{
	text = text.trim();
	foreach (i, parameter : generic.parameters)
	{
		if (parameter.text != text) continue;
		if (!found[i] && (actual.kind == CONST) == (generic.values[i] != NO_TYPE)) found[i] = actual;
		return;
	}
	if (actual.kind != TYPE) return;
	DataType type = actual.type;
	bool pointer = text.starts_with("ptr(");
	if (pointer || text.starts_with("array("))
	{
		if (pointer ? !type.is_typed_pointer() : !type.is_slice()) return;
		Symbol* inner = self.known_symbol(type.info().pointee);
		sz start = text.index_of_char('(')!! + 1;
		if (inner) self.deduce(generic, text[start:text.len - start - 1], inner, found);
		return;
	}
	sz? open = text.index_of_char('[');
	if (catch open) return;
	Symbol*? named = self.lookup_type(text[:open]);
	if (catch named) return;
	if (!actual.origin || actual.origin.full != named.name) return;
	int depth;
	sz first = open + 1;
	sz index;
	for (sz i = first; i < text.len && index < actual.arguments.len; i++)
	{
		char c = text[i];
		if ((c == ',' && !depth) || i == text.len - 1)
		{
			self.deduce(generic, text[first:i - first], actual.arguments[index++], found);
			first = i + 1;
		}
		if (c == '(' || c == '[') depth++;
		if (c == ')' || c == ']') depth--;
	}
}

fn Symbol* Parser.known_symbol(&self, DataType type)
{
	if (type.is_struct() || type.is_typed_pointer() || type.is_function()) return self.symbol_of(type);
	return self.symbols.get_ref(type.label()) ?? null;
}

<*
 The type of the operand whose first cell, or last one when `down`, is at `position`, which moves past it; null
 when the stack ends there. An `alloc` pushes the cells of a view without its struct.
*>
fn Symbol* Parser.operand_at(&self, Stack* stack, long* position, String pattern, bool down)
{
	long at = *position;
	long left = down ? at + 1 : stack.len() - at;
	if (left <= 0) return null;
	Cell cell = (*stack)[at];
	long taken = 1;
	Symbol* symbol;
	if (pattern.starts_with("array(") && left > 1)
	{
		DataType data = (*stack)[down ? at : at + 1].type;
		if (!data.is_typed_pointer()) return null;
		Symbol* element = self.known_symbol(data.pointee());
		if (!element) return null;
		symbol = self.slice_symbol(element);
		taken = 2;
	}
	else
	{
		symbol = self.known_symbol(cell.type);
		if (cell.group)
		{
			// The whole struct, or a member left alone.
			Symbol* whole = ((DataType)(cell.group - 1)).info().symbol;
			long count = whole.members.len();
			long first = down ? at + 1 - count : at;
			bool complete = count <= left;
			for (long i = 0; complete && i < count; i++)
			{
				Cell part = (*stack)[first + i];
				complete = part.group == cell.group && part.type == whole.members[i].type;
			}
			if (complete)
			{
				symbol = whole;
				taken = count;
			}
		}
	}
	*position = down ? at - taken : at + taken;
	return symbol;
}

<*
 The operator that `source` makes for the types of `operands`, null for one that is missing; false when they do
 not give all its type parameters. Its function has only the signature.
*>
fn bool Parser.candidate(&self, GenericOperator* source, Symbol*[] operands, Token* use, Operator* made)
{
	Generic* generic = source.generic;
	Symbol*[] arguments = mem::temp_array(Symbol*, generic.parameters.len());
	Token* origin = instance_origin(use, generic);
	self.enter_generic(generic);
	foreach (i, operand : operands) if (operand) self.deduce(generic, source.operands[i], operand, arguments);
	foreach (argument : arguments)
	{
		if (argument) continue;
		self.leave_generic();
		return false;
	}
	sz mark = self.bind(generic, arguments);
	List{Param} params;
	self.push_buffer(expanded(generic.words.array_view()[:generic.body], origin));
	Function* function = mem::tnew(Function, { .token = generic.name });
	function.signature = self.signature(AS, &params, generic.name);
	self.leave_generic();
	self.unbind(mark);
	*made = { .op = source.op, .strict = source.strict, .function = function, .generic = source, .arguments = arguments };
	foreach (param : params)
	{
		made.params.push(param.type);
		made.cells += param.type.members.len();
	}
	return true;
}

<*
 The generic operators `op` whose types are found: from the stack above `depth` for `at`, from `pointer` for a read
 or a write, else from the top of the stack, then in the other order.
*>
fn List{Operator} Lowerer.generic_candidates(&self, Intrinsic op, Token* use, long depth = 0, DataType pointer = NO_TYPE)
{
	List{Operator} made;
	made.tinit();
	bool exists;
	foreach (&source : method_parser.generic_operators) if (source.op == op) exists = true;
	if (!exists) return made;
	method_parser.@while_lowering(self.unit.program)
	{
		foreach (&source : method_parser.generic_operators)
		{
			if (source.op != op) continue;
			sz count = source.operands.len();
			for (int turn = 0; turn < (count == 2 && !source.strict ? 2 : 1); turn++)
			{
				Symbol*[] operands = mem::temp_array(Symbol*, count);
				long position = op == AT ? depth : self.stack.len() - 1;
				if (pointer != NO_TYPE)
				{
					operands[^1] = method_parser.known_symbol(pointer);
				}
				else
				{
					for (sz k = 0; k < count; k++)
					{
						sz i = op == AT || turn ? k : count - 1 - k;
						operands[i] = method_parser.operand_at(&self.stack, &position, source.operands[i], op != AT);
						if (!operands[i] && op == AT) break;
					}
				}
				Operator candidate;
				if (!method_parser.candidate(source, operands, use, &candidate)) continue;
				bool same = true;
				if (pointer == NO_TYPE && op != AT)
				{
					foreach (i, param : candidate.params) if (!operands[i] || operands[i].type != param.type) same = false;
				}
				if (!same) continue;
				candidate.reversed = turn == 1;
				if (pointer != NO_TYPE && candidate.params[^1].type != pointer) continue;
				made.push(candidate);
				break;
			}
		}
	};
	if (op != AT && made.len() > 1)
	{
		report(use, OPERATOR_DEFINED, "several generic operators `%s` take these types", op.word);
		foreach (&candidate : made) note(candidate.function.token.loc, "this one takes `%s`", describe_params(candidate));
		help("remove one of them, or define the operator for exactly these types: it comes before the generic ones");
		abort_compilation();
	}
	return made;
}

<*
 The function of a chosen operator: that of a generic one is compiled the first time.
*>
fn Function* Lowerer.operator_function(&self, Operator* operator, Token* use)
{
	if (!operator.generic) return operator.function;
	Generic* generic = operator.generic.generic;
	DString text;
	text.tinit();
	text.appendf("%s[", generic.full);
	foreach (i, param : operator.params) text.appendf(i ? ",%s" : "%s", spelled(param.type));
	text.append_char(']');
	String name = text.str_view();
	if (try known = method_parser.symbols.get_ref(name)) return known.function;
	Function* function;
	method_parser.@while_lowering(self.unit.program)
	{
		method_parser.instantiate(use, generic, name, operator.arguments);
		function = method_parser.symbols.get_ref(name)!!.function;
		function.internal = true;
		operator.function = function;
		method_parser.check_operator(function.token, operator, operator.strict);
		while (method_parser.next_instance() || method_parser.check_claims()) while (try token = method_parser.next()) method_parser.parse(token);
	};
	return function;
}

<*
 The function of the operator `,` or `.` that reads or writes through exactly this pointer type, or null.
*>
fn Function* Lowerer.accessor(&self, Intrinsic op, DataType pointer, Token* use)
{
	if (Operator* operator = self.unit.program.accessor(op, pointer)) return operator.function;
	List{Operator} made = self.generic_candidates(op, use, 0, pointer);
	return made.len() ? self.operator_function(&made[0], use) : null;
}
