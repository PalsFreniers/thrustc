# Models

A model lists methods. A value of a model holds a value of any type that has them, and calls the methods of that type: a function that takes a `Shape` works with every type that has the methods of `Shape`.

@example models

## Declaring a model

```text
model <name> [is <model> and …] has
  fn <method> <parameters> -> <results> end
  fn <method> <parameters> -> <results> as <body> end
  …
end
```

Each method is written as an `extern`, without its receiver: the receiver is always a pointer to the value, so a method of a model can change it. A model can have no methods: every type has them all.

`Self` is the type that satisfies the model, in the signatures and the bodies of its methods: `fn less Self other -> bool end` takes a value of the same type, by copy, and `ptr Self` its address.

A method with a body is used by the types that have no method of its name: the body is compiled for each of them, as an instance of a generic, with `self` its receiver, a `ptr Self`. A type that has its own method uses it instead. A type gets the body when it says that it is the model, with `is`, when a type parameter takes it (see below), or when it becomes a value of the model. `:as` gives the bodies only to the types that say that they are the model: another type satisfies it there only with a method of its own for each method of the model.

A model can be other models, named after `is`: it has their methods first, so a type that satisfies it has them all, and a value of the model is a value of each of them. The same model reached twice is one; two methods of the same name from two models are refused.

@example traits

## Satisfying a model

A type satisfies a model when it has each of its methods (see [Methods](methods)), with the same parameters and results and a pointer to the type as its last parameter: for `Shape` above, `fn Circle:area ptr Circle self -> float64 as … end`.

A `private` method counts only where it can be called: inside its namespace. Out of it, `@Shape` and `is Shape` refuse the type ([E0319](errors/names), [E0318](errors/names)) and `:as[Shape]` gives `none`; a function of the namespace can still make the value of the model and give it out.

A type does not need to say so, but it can, with `is` after its name: the compiler then checks its methods once the whole program is read ([E0318](errors/names)). `and` names several models:

```thrust
struct Circle is Shape and Named float64 radius end
enum uint8 Size is Named SMALL BIG end
type int as Meters is Named
```

`is` is written after the name in every declaration of a type: `struct` and `union`, generic or not, where each instance is checked, `enum` and `type`. Out of the declaration, at the top level, `<type> is <model> and … end` says it for a type declared elsewhere, such as `int is Ordered end`.

## Type parameters that want models

A type parameter of a generic function, struct or union can want models: `fn largest[T is Ordered]`, `struct Set[T is Hash and Equal,V]`. Each instance checks that its types satisfy them, once the program is read ([E0321](errors/names)); the body is still compiled for each instance, so it can call the methods of the models on its values, including those that take a `Self`. The models do not limit it either: the body can call other methods, which the types of each instance must then have.

## Values of a model

A value of a model holds two addresses: the table of the methods of the type of its value, and the address of that value, which is not copied. It is a value like the others: a parameter, a binding, a member of a struct, or a value of a `va_list`.

| Word | Stack | Effect |
| --- | --- | --- |
| `@<model>` | `ptr T -> <model>` | The value of the model for the value at the address; `T` must satisfy the model ([E0319](errors/names)). |
| `@<model>` | `<other model> -> <model>` | The same value, when the model is one of the models of the other one, without a search. |
| `:as[<model>]` | `<other model> -> Option[<model>]` | The same value as a value of the model when its type satisfies it, else `none`. |
| `i args :as[<model>]` | `index va_list -> Option[<model>]` | The value `i` of the `va_list`, as a value of the model when its type satisfies it, else `none`; only a type that says `is <model>` takes its bodies (`addin "std/option"`). |
| `:<method>` | `<parameters> <model> -> <results>` | Calls the method of the type of the value, with its address; not a method that takes or gives a `Self`, whose type the value does not know ([E0322](errors/names)). |
| `:type` | `<model> -> uint64` | The `typeid` of the type of the value. |
| `:type_name` | `<model> -> str` | Its name, such as `Circle`. |

The address must stay valid as long as the value of the model is used: that of an `alloc`, of a parameter `ptr T`, or of a value of a `va_list` in the function that made it. `:as` knows the types of the program being compiled: in a library built apart, a value of a type that only the program declares gives `none`. A model without methods nor models of its own, such as `model Any has end`, is satisfied by every type: `:as[Any]` always gives the value, even in a library, without a search; it knows only `:type` and `:type_name`.
