# Definitions and names

The errors of the names that the code declares and uses: words, types, parameters, bindings and includes, see [Macros, constants and functions](definitions), [Bindings](bindings) and [Types](types).

## E0301: unknown word

The word is not a function, a macro, a constant, an alloc, a binding, an enumerator, an intrinsic or a keyword known at this place. A name must be declared before the code that uses it, and a binding only exists until the `end` of its `let` or `peek`. The compiler suggests the closest known name.

```thrust
fn answer -> int as 42 end
fn main -> int as answr end
```

Fix the name, or declare it before this place:

```thrust
fn answer -> int as 42 end
fn main -> int as answer end
```

## E0302: unknown type

The name is not a built-in type nor a type declared with `struct`, `union`, `enum`, `type` or `alias` before this place. The compiler suggests the closest known type.

```thrust
fn twice integer x -> int as x 2 * end
fn main -> int as 0 end
```

Fix the name of the type:

```thrust
fn twice int x -> int as x 2 * end
fn main -> int as 0 twice end
```

## E0303: name that is not a type

A type was expected, and the name is declared as something else, such as a constant or a function.

```thrust
const LIMIT 10 end
fn check LIMIT x as end
fn main -> int as 0 end
```

Use a type:

```thrust
const LIMIT 10 end
fn check int x as end
fn main -> int as LIMIT check 0 end
```

## E0304: missing type

`type`, `alias` and the type assertions expect a type name at this place.

```thrust
alias 42 as Number
fn main -> int as 0 end
```

Write a type:

```thrust
alias int as Number
fn main -> int as 0 end
```

## E0305: name defined twice

A name has one definition in the whole program. A parameter or a binding can hide a name declared outside of the function, with the warning W0301, but not another parameter or binding declared with it.

```thrust
const LIMIT 10 end
const LIMIT 20 end
fn main -> int as 0 end
```

Remove one of the definitions, or rename it:

```thrust
const LIMIT 10 end
const MAXIMUM 20 end
fn main -> int as 0 end
```

## E0306: redefined intrinsic

The intrinsic words, such as `dup`, `+` or `syscall`, are part of the language: no definition can take their name.

```thrust
fn dup as end
fn main -> int as 0 end
```

Choose another name:

```thrust
fn duplicate as end
fn main -> int as duplicate 0 end
```

## E0307: parameter or binding declared twice

The parameters of a function, and the names of a `let` or `peek`, each need their own name.

```thrust
fn add int a int a -> int as a a + end
fn main -> int as 0 end
```

Rename one of them:

```thrust
fn add int a int b -> int as a b + end
fn main -> int as 1 2 add end
```

## E0308: included file not found

`addin "name"` includes `name.thrt`. A name that starts with `.` is relative to the including file, the others are searched in the directories given with `-I`, then in the standard library (see [Command line](cli)). The note lists the directories that were searched.

```thrust
addin "./missing"
fn main -> int as 0 end
```

Fix the path, or give its directory with `-I`. Here the file is not needed:

```thrust
fn main -> int as 0 end
```

## E0309: invalid bindings

`let` and `peek` list the bindings, each written `<type> <name>` or `any <name>`, then `in`. There is at least one binding, and their names contain no `.`.

```thrust
fn main -> int as 1 let int a 0 end
```

End the bindings with `in`, then write the code that uses them:

```thrust
fn main -> int as 1 let int a in a end end
```

## E0310: invalid addrof

`addrof` pushes the address of a parameter, of a typed binding, of a member such as `p.x`, or of a function. Constants and macros have no address.

```thrust
const LIMIT 10 end
fn main -> int as addrof LIMIT _ 0 end
```

Take the address of something stored, for example a binding:

```thrust
fn main -> int as 10 let int limit in addrof limit _ end 0 end
```

## E0311: unknown namespace

`use` names a namespace declared before it.

```thrust
use geo
fn main -> int as 0 end
```

Declare the namespace first:

```thrust
namespace geo fn zero -> int as 0 end end
use geo
fn main -> int as zero end
```

## E0312: private name

A `private` declaration is seen only in its namespace and in the namespaces inside it.

```thrust
namespace geo private fn square int n -> int as n n * end end
fn main -> int as 3 geo::square end
```

Use it from a function of the namespace, or remove `private`:

```thrust
namespace geo
  private fn square int n -> int as n n * end
  fn nine -> int as 3 square end
end
fn main -> int as geo::nine end
```

## E0313: ambiguous name

A name without its prefix is found in two namespaces opened with `use`.

```thrust
namespace a fn zero -> int as 0 end end
namespace b fn zero -> int as 0 end end
use a
use b
fn main -> int as zero end
```

Write it in full:

```thrust
namespace a fn zero -> int as 0 end end
namespace b fn zero -> int as 0 end end
use a
use b
fn main -> int as a::zero b::zero + end
```

## E0314: qualified declaration

A declaration is named without `::`: its namespace gives the prefix. The alias of a `use` is a name without `::` too.

```thrust
const geo::ZERO 0 end
fn main -> int as 0 end
```

Declare it inside the namespace:

```thrust
namespace geo const ZERO 0 end end
fn main -> int as geo::ZERO end
```

## E0315: method of something else than a type

A method is declared on a type, written before `:`; `fn List[T]:push` needs a generic struct or union.

```thrust
const LIMIT 10 end
fn LIMIT:twice int self -> int as self 2 * end
fn main -> int as 0 end
```

Name a type:

```thrust
fn int:twice int self -> int as self 2 * end
fn main -> int as 3 int:twice end
```

## E0316: method without its receiver

The last parameter of a method of `Point` is its receiver, a `Point` or a `ptr Point`: `:name` finds the method from it, on top of the stack.

```thrust
struct Point int x int y end
fn Point:norm int k -> int as k end
fn main -> int as 0 end
```

End the parameters with the receiver:

```thrust
struct Point int x int y end
fn Point:norm int k Point self -> int as self.x k * end
fn main -> int as 0 end
```

## E0317: word removed from the language

`#c`, the number of arguments, was removed: `#v` is the `array str` of the arguments, the name of the program first.

```thrust
fn main -> int as #c end
```

Take the length of `#v`:

```thrust
fn main -> int as #v.len @int end
```

## E0318: type that does not satisfy its model

A type that writes `is <model>` must have each method of the model, with the same signature and a pointer to the type as its receiver; `is` names only models. It is checked once the whole program is read, for each instance of a generic type.

```thrust
model Shape has fn area -> float64 end end
struct Square is Shape float64 side end
fn Square:area Square self -> float64 as self.side dup * end
fn main -> int as 0 end
```

Take the receiver by its address:

```thrust
model Shape has fn area -> float64 end end
struct Square is Shape float64 side end
fn Square:area ptr Square self -> float64 as self ,Square.side dup * end
fn main -> int as 0 end
```

## E0319: value that cannot be a model

`@<model>` takes the address of a value whose type has each method of the model, with the same signature and a pointer to the type as its receiver, whether the type writes `is` or not.

```thrust
model Shape has fn area -> float64 end end
struct Square float64 side end
fn main -> int as alloc Square square 1 end square @Shape _ _ 0 end
```

Declare the methods of the model for the type:

```thrust
model Shape has fn area -> float64 end end
struct Square float64 side end
fn Square:area ptr Square self -> float64 as self ,Square.side dup * end
fn main -> int as alloc Square square 1 end square @Shape _ _ 0 end
```

## E0320: method of a model built into the language

A value of a model has `:type` and `:type_name`, those of the type of its value: a model cannot declare methods with these names.

```thrust
model Named has fn type_name -> str end end
fn main -> int as 0 end
```

Choose another name:

```thrust
model Named has fn name -> str end end
fn main -> int as 0 end
```

## E0321: type that a type parameter does not take

A type parameter that wants a model takes only the types that satisfy it, checked for each instance once the program is read.

```thrust
model Ordered has fn less Self other -> bool end end
fn smaller[T is Ordered] T a T b -> T as a end
fn main -> int as true false smaller[bool] _ 0 end
```

Declare the methods of the model for the type, or give another type:

```thrust
model Ordered has fn less Self other -> bool end end
fn int:less int other ptr int self -> bool as self , other < end
fn smaller[T is Ordered] T a T b -> T as a end
fn main -> int as 1 2 smaller[int] _ 0 end
```

## E0322: method of a model that takes a `Self`

A value of a model does not know the type of its value, so it cannot call a method that takes or gives a `Self`.

```thrust
model Ordered has fn less Self other -> bool end end
fn int:less int other ptr int self -> bool as self , other < end
fn main -> int as alloc int a 1 end a @Ordered let Ordered o in 2 o :less _ end 0 end
```

Call it on a value of the type, or in a generic function whose type parameter wants the model:

```thrust
model Ordered has fn less Self other -> bool end end
fn int:less int other ptr int self -> bool as self , other < end
fn main -> int as alloc int a 1 end 2 a :less _ 0 end
```

## W0301: binding that hides a name

A parameter or a binding can have the name of a function, a constant or a type declared outside of the function, but not of a macro: in its scope, the name is the binding. The standard library does not give this warning.

```thrust
fn next -> int as 1 end
fn main -> int as 5 let int next in next end end
```

Rename the binding, or put the function in a namespace and call it by its full name:

```thrust
fn next -> int as 1 end
fn main -> int as next 5 let int following in following + end end
```

## W0302: function never used

Nothing reaches the function: no call, no `addrof` and no model from the entry function, the hooks, the exported functions and those of `#pragma keep`. It is checked, but left out of the program.

```thrust
fn twice int x -> int as x 2 * end
fn main -> int as 0 end
```

Call it, remove it, or keep it with `#pragma keep twice` when only an `asm` block or another program calls it:

```thrust
fn twice int x -> int as x 2 * end
fn main -> int as 0 twice end
```
