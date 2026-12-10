module thrust;
import std::collections;

<*
 `defer <words> end`: words kept until their block ends, then compiled at each way out of it.
*>
struct Deferred
{
	sz       depth;    // The number of blocks open where it is written: it belongs to the last one.
	Token*   keyword;
	Token*[] words;
	Token*   end;
}

fn void Parser.deferral(&self, Token* keyword)
{
	// The words of a deferred code, compiled where the block ends.
	if (keyword.replay) return self.open(keyword, DEFER);
	if (!self.current) self.function_only(keyword);
	sz depth = self.blocks.len();
	OpKind kind = self.program.ops[self.blocks[depth - 1]].kind;
	if (kind == IF || kind == ELIF || kind == WHILE) self.misplaced(keyword, "`defer` is not allowed in a condition", "write it in the body of the block, after `go`");
	List{Token*} words;
	words.tinit();
	int nesting;
	while (true)
	{
		Token*? popped = self.next();
		if (catch popped) unclosed_definition(keyword, "expected `end` at the end of the deferred code");
		Token* token = popped;
		if (token.kind == KEYWORD)
		{
			if (token.keyword == END)
			{
				if (!nesting)
				{
					self.deferred.push({ depth, keyword, words.array_view(), token });
					return;
				}
				nesting--;
			}
			else if (opens_block(token.keyword))
			{
				nesting++;
			}
			else if (token.keyword == RET || token.keyword == TRY)
			{
				self.misplaced(token, string::tformat("`%s` is not allowed in deferred code", token.text), "the deferred code runs while its block is left: let it end with its `end`");
			}
		}
		words.push(token);
	}
}

<*
 Compiles the deferred code of the blocks from the `depth`-th, the last written first, then reads
 `closing` again. The code stays deferred for the other ways out of its block when `keep`.
*>
fn bool Parser.run_deferred(&self, sz depth, Token* closing, bool keep)
{
	List{Token*} words;
	words.tinit();
	sz first = self.deferred.len();
	while (first > 0 && self.deferred[first - 1].depth >= depth) first--;
	if (first == self.deferred.len()) return false;
	for (sz i = self.deferred.len(); i > first; i--)
	{
		Deferred* deferred = &self.deferred[i - 1];
		Token* marker = mem::tnew(Token, *deferred.keyword);
		marker.replay = true;
		words.push(marker);
		foreach (word : deferred.words) words.push(word);
		words.push(deferred.end);
	}
	if (!keep) while (self.deferred.len() > first) self.deferred.pop()!!;
	words.push(closing);
	self.push_buffer(words.array_view());
	return true;
}

<*
 `try`: an `if` whose condition is the failure of the value on top of the stack and whose body returns it,
 after the deferred code of the function, as `ret` does; the value is unwrapped after it.
*>
fn void Parser.try_word(&self, Token* token)
{
	if (!self.current) self.function_only(token);
	if (self.returning != token)
	{
		self.open(token, IF);
		self.program.ops.push({ .kind = TRY_CHECK, .token = token });
		self.go(token);
		if (self.run_deferred(0, token, true))
		{
			self.returning = token;
			return;
		}
	}
	self.returning = null;
	self.program.ops.push({ .kind = TRY_RETURN, .token = token });
	self.end(token);
	self.program.ops.push({ .kind = TRY_VALUE, .token = token });
}
