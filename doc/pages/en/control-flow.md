# Control flow

## Branches

```text
if <condition> go <body> [elif <condition> go <body>]* [else <body>] end
```

The condition is any code that leaves a `bool` on top of the stack. Every path through a branch must leave a stack with the same types, and a branch without `else` must not change the stack.

@example branches

## Loops

```text
during <condition> go <body> end
```

The condition runs before every turn and the body runs while it is `true`. The body must leave the stack as it found it.

@example loops

The condition can hold code that is not a test: `during <work> <test> go end` runs `<work>` until `<test>` is false, like a do-while loop.

## Returning early

`ret` leaves the function at once. The stack must hold the results of the function at that point.

@example early_return

## Deferred code

```text
defer <code> end
```

keeps `<code>` until its block is left: at the `end` of the block, before the `else` or `elif` that closes a branch, and at each `ret` inside the block. The deferred codes of a block run in the reverse of their order, the last written first, and those of the inner blocks before those of the outer ones. A `defer` in a loop runs at the end of each iteration. It frees what its block took, right where it was taken:

@example defer

The deferred code starts from an empty stack and must leave it empty: it uses the bindings, the parameters and the globals, and leaves the results of a `ret` untouched. It cannot hold a `ret`, and is written in the body of a block, not in its condition. A `defer` is copied at each way out of its block, so a block left by several `ret` holds several copies of it.
