# Models

A model lists methods. A value of a model holds a value of any type that has them, and calls the methods of that type: a function that takes a `Shape` works with every type that has the methods of `Shape`.

@example models

The syntax of the models is a first one, which will change.

## Declaring a model

```text
model <name> has
  fn <method> <parameters> -> <results> end
  …
end
```

Each method is written as an `extern`, without its receiver: the receiver is always a pointer to the value, so a method of a model can change it. A model can have no methods: every type has them all.

## Satisfying a model

A type satisfies a model when it has each of its methods (see [Methods](methods)), with the same parameters and results and a pointer to the type as its last parameter: for `Shape` above, `fn Circle:area ptr Circle self -> float64 as … end`.

A type does not need to say so, but it can, with `is` after its name: the compiler then checks its methods once the whole program is read ([E0318](errors/names)). `and` names several models:

```thrust
struct Circle is Shape and Named float64 radius end
enum uint8 Size is Named SMALL BIG end
type int as Meters is Named
```

`is` is written after the name in every declaration of a type: `struct` and `union`, generic or not, where each instance is checked, `enum` and `type`.

## Values of a model

A value of a model is two cells: the table of the methods of the type of its value, and the address of that value, which is not copied. It is a value like the others: a parameter, a binding, a member of a struct, or a value of a `va_list`.

| Word | Stack | Effect |
| --- | --- | --- |
| `@<model>` | `ptr T -> <model>` | The value of the model for the value at the address; `T` must satisfy the model ([E0319](errors/names)). |
| `i args :as[<model>]` | `index va_list -> Option[<model>]` | The value `i` of the `va_list`, as a value of the model when its type satisfies it, else `none` (`addin "std/option"`). |
| `:<method>` | `<parameters> <model> -> <results>` | Calls the method of the type of the value, with its address. |
| `:type` | `<model> -> uint64` | The `typeid` of the type of the value. |
| `:type_name` | `<model> -> str` | Its name, such as `Circle`. |

The address must stay valid as long as the value of the model is used: that of an `alloc`, of a parameter `ptr T`, or of a value of a `va_list` in the function that made it. `:as` knows the types of the program being compiled: in a library built apart, a value of a type that only the program declares gives `none`.
