# Generics

The errors of generic functions, structs and unions: their type parameters, and the types given to their instances, see [Generics](generics).

## E1001: generic without its types

A generic function, struct or union is used through an instance, with its types between brackets: `max[int]`, `Pair[int,int]`. The types are never guessed from the stack.

```thrust
fn max[T] T a T b -> T as if a b > go a else b end end
fn main -> int as 3 7 max end
```

Give the types:

```thrust
fn max[T] T a T b -> T as if a b > go a else b end end
fn main -> int as 3 7 max[int] end
```

## E1002: wrong number of types

An instance gives one type for each type parameter of the function, in order.

```thrust
fn max[T] T a T b -> T as if a b > go a else b end end
fn main -> int as 3 7 max[int,int] end
```

Give as many types as there are parameters:

```thrust
fn max[T] T a T b -> T as if a b > go a else b end end
fn main -> int as 3 7 max[int] end
```

## E1003: types given to a name that is not generic

Only a generic function, struct or union takes types between brackets.

```thrust
fn double int n -> int as n 2 * end
fn main -> int as 3 double[int] end
```

Remove the types, or make the function generic:

```thrust
fn double int n -> int as n 2 * end
fn main -> int as 3 double end
```

## E1004: malformed list of types

The types are between `[` and `]`, separated by commas, without spaces since the list is part of the word. A pointer is written `ptr(T)` and a view `array(T)`.

```thrust
fn first[T] ptr T place -> T as place ,T end
alloc int value end
fn main -> int as value first[ptr int] end
```

Write the pointer as in the casts:

```thrust
fn first[T] ptr T place -> T as place ,T end
alloc int value end
fn main -> int as value first[int] end
```

## E1005: malformed type parameters

The type parameters of a generic function are names, separated by commas between `[` and `]`, without spaces. A name is made of letters, digits and `_`, and does not start with a digit.

```thrust
fn max[T,] T a T b -> T as if a b > go a else b end end
fn main -> int as 3 7 max[int] end
```

Remove the empty parameter:

```thrust
fn max[T] T a T b -> T as if a b > go a else b end end
fn main -> int as 3 7 max[int] end
```

## E1006: duplicate type parameter

Each type parameter of a function has its own name.

```thrust
fn pair[T,T] T a T b -> T T as a b end
fn main -> int as 1 2 pair[int,int] _ end
```

Rename one of them:

```thrust
fn pair[A,B] A a B b -> A B as a b end
fn main -> int as 1 2 pair[int,int] _ end
```

## E1007: type parameter that hides a name

A type parameter cannot have the name of a type, a function or another definition, nor of a word of the language: in the function, the name would no longer mean the same thing.

```thrust
fn max[int] int a int b -> int as if a b > go a else b end end
fn main -> int as 3 7 max[int] end
```

Choose another name:

```thrust
fn max[T] T a T b -> T as if a b > go a else b end end
fn main -> int as 3 7 max[int] end
```

## E1008: instantiation limit exceeded

A generic function that uses itself with new types, such as `ptr(T)` from `T`, creates a new instance at each level and never ends; so does a generic struct with a member that points to such an instance. The depth is limited like the expansions of macros, by the limit of the file that declares the generic.

```thrust
fn deep[T] T a -> T as 0 @ptr(T) deep[ptr(T)] _ a end
fn main -> int as 1 deep[int] end
```

Use the same types, or end the recursion with a function that is not generic:

```thrust
fn deep[T] T a -> T as a end
fn main -> int as 1 deep[int] end
```
