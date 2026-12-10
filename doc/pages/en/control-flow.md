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
