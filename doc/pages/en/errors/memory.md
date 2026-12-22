# Memory and aggregates

The errors of `alloc`, pointers, structs, unions and arrays, see [Memory](memory) and [Structs, unions and arrays](aggregates).

## E0501: invalid alloc size

The count of an `alloc` is a compile time integer of at least 1, and `alloc any` takes a size in bytes.

```thrust
alloc int values 0 end
fn main -> int as 0 end
```

Reserve at least one element:

```thrust
alloc int values 1 end
fn main -> int as 0 end
```

## E0502: type that contains itself

A struct or a union cannot contain itself: its size would be infinite. It can contain a pointer to itself.

```thrust
struct Node int value Node next end
fn main -> int as 0 end
```

Use a pointer:

```thrust
struct Node int value ptr Node next end
fn main -> int as 0 end
```

## E0503: array too large

An array member holds at most 4096 elements, and `.*` and `range` push at most 4096 values.

```thrust
struct Big alloc int cells 5000 end end
fn main -> int as 0 end
```

Point to a larger `alloc` instead:

```thrust
struct Big ptr int cells end
fn main -> int as 0 end
```

## E0504: member declared twice

The members of a struct or of a union each have their own name.

```thrust
struct Point int x int x end
fn main -> int as 0 end
```

Rename one of them:

```thrust
struct Point int x int y end
fn main -> int as 0 end
```

## E0505: empty struct or union

A struct or a union has at least one member.

```thrust
struct Empty end
fn main -> int as 0 end
```

Declare its members:

```thrust
struct Flag bool set end
fn main -> int as 0 end
```

## E0506: ambiguous union member

A union is made from the values of one of its members, chosen by their exact types. Here two members of different types have the same values on the stack.

```thrust
struct Pair int a int b end
struct Span int start int stop end
union Shape Pair pair Span span end
fn take Shape s as end
fn main -> int as 1 2 take 0 end
```

Write the member through a pointer to it, then read the union:

```thrust
struct Pair int a int b end
struct Span int start int stop end
union Shape Pair pair Span span end
alloc Shape shape end
fn take Shape s as end
fn main -> int as 1 2 shape @ptr(Pair) . shape , take 0 end
```

## E0507: values that are no union member

The values on the stack must have the exact types of one member of the union: no conversion is made.

```thrust
union Word uint32 bits float32 real end
fn take Word w as end
fn main -> int as 1 @uint8 take 0 end
```

Push the values of a member, with its types:

```thrust
union Word uint32 bits float32 real end
fn take Word w as end
fn main -> int as 1 @uint32 take 0 end
```

## E0508: unknown member

The struct or the union has no member of this name. The compiler suggests the closest member.

```thrust
struct Point int x int y end
fn left Point p -> int as p.z end
fn main -> int as 0 end
```

Use one of its members:

```thrust
struct Point int x int y end
fn left Point p -> int as p.x end
fn main -> int as addrof left _ 0 end
```

## E0509: value without members

Members exist on structs and unions, on a `ptr` to one, and on an `alloc` of one. Other values have none.

```thrust
alloc int counter end
fn main -> int as counter.value end
```

Read the value with `,`:

```thrust
alloc int counter end
fn main -> int as counter , end
```

## E0510: offsetof through a pointer

`offsetof` gives an offset inside one struct. A path that goes through a pointer member reaches another struct, somewhere else in memory.

```thrust
struct Node int value end
struct List ptr Node head end
fn main -> int as offsetof List head.value end
```

Ask the struct that holds the member:

```thrust
struct Node int value end
struct List ptr Node head end
fn main -> int as offsetof Node value end
```

## E0511: array member that does not exist

An array only has `len`, `data` and its elements, `items.2`, whose index is written as a number. `len` and `data` are values: they cannot be written and have no address. An element whose index is computed is reached with `at`.

```thrust
alloc int values 4 end
fn main -> int as values.first end
```

Name an element:

```thrust
alloc int values 4 end
fn main -> int as values.items.0 end
```

## E0512: index out of bounds

The index is known while compiling and is not an element of the array: they go from 0 to the length minus 1. In `range` and `view`, a negative bound counts from the end.

```thrust
alloc int values 4 end
fn main -> int as at values 4 end , end
```

Use an index of the array:

```thrust
alloc int values 4 end
fn main -> int as at values 3 end , end
```

## E0513: index of the wrong type

The index of `at` on an array and the bounds of `range` and `view` are integers. For a type with an `operator at`, the indices are those that one of its operators takes, and only one of them: cast them when several could convert them.

```thrust
alloc int values 4 end
fn main -> int as at values true end , end
```

Use an integer:

```thrust
alloc int values 4 end
fn main -> int as at values 0 end , end
```

## E0514: invalid range

`range` and `view` take `[ start : stop ]`, and `range` also `[ start : stop : step ]`. Each part can be omitted, the `:` cannot, and the step is not 0.

```thrust
alloc int values 4 end
fn main -> int as values.range [ 1 ] end
```

Write the `:`:

```thrust
alloc int values 4 end
fn main -> int as values.range [ 1 : 2 ] end
```

## E0515: array of unknown length

`.*` and `range` push one value per element, so the compiler must know the length: an `alloc` or an array member. The length of an `array T` parameter is only known when the program runs.

```thrust
fn first array int values -> int as values.range [ 0 : 1 ] end
fn main -> int as 0 end
```

Use `at` or `view`, which work on any array:

```thrust
fn first array int values -> int as at values 0 end , end
fn main -> int as addrof first _ 0 end
```

## E0516: pointer expected

`,` and `.` need a `ptr T`, and `,8` to `.64` any pointer. Members, `,T` and `.T`, `at` and `view` also need an address or an array.

```thrust
fn main -> int as 5 , end
```

Use the address of the memory to read:

```thrust
alloc int counter end
fn main -> int as counter , end
```

## E0517: value that cannot be stored

`.` writes the values below the address as the type that the pointer points to, with the conversions of an argument. The note shows where the value is stored.

```thrust
alloc int counter end
fn main -> int as true counter . 0 end
```

Store a value of the type of the memory:

```thrust
alloc int counter end
fn main -> int as 5 counter . 0 end
```

## W0501: index out of bounds without checks

With `--unsafe-arrays`, an index out of bounds known while compiling is only a warning, and the program reads or writes outside of the array.

```thrust
// thrust --unsafe-arrays
alloc int values 4 end
fn main -> int as at values 4 end , end
```

Use an index of the array:

```thrust
// thrust --unsafe-arrays
alloc int values 4 end
fn main -> int as at values 3 end , end
```
