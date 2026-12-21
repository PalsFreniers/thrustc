# Methods

## Declaring

```text
fn <type>:<name> <parameters> <receiver> -> <results> as <body> end
```

declares a method of a type: a function named `Point:norm` whose **last parameter**, the receiver, is a `Point` or a `ptr Point`. A `Point` receiver is a copy of the value; a `ptr Point` receiver changes the value in place. Any type has methods: structs, unions, enums, `type` and the built-in types, such as `fn int:twice int self -> int`.

## Calling

`:norm` calls the method `norm` of the value on top of the stack: the receiver is on top, its arguments below it, like the address of `.`. The method is chosen from the type of the receiver while the program is checked:

@example methods

The receiver must be what the method takes: a method on `ptr Point` needs a pointer, such as the name of an `alloc` or a parameter `ptr Point`, and a method on `Point` needs the value, read with `,`. `Point:norm` calls the method directly, like a function; `addrof Point:norm` pushes its address.

In a namespace, a method is named after its type, `geo::Point:norm`, and `private` keeps it to the namespace like the other declarations.

## Methods of generic types

```text
fn <type>[<parameter>,…]:<name> <parameters> <receiver> -> <results> as <body> end
```

declares a method of every instance of a generic struct or union. The type parameters are those of the type, in order, under the names that the method gives them. The method is made for an instance the first time it is called on it: `:push` on a `ptr List[int]` makes `List[int]:push`, with its checks, see [Generics](generics). `List[int]:push` calls it directly.

The functions that take a [model](models) take every type that has its methods.
