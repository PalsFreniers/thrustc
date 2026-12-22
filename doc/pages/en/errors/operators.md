# Operators and function pointers

The errors of the operators that a program defines and of function pointers, see [Operators](operators) and [Function pointers](function-pointers).

## E0701: operator that cannot be defined

`operator` is followed by one of the operators that a program can define: `+ - * / % << >> & | ^ = != < > <= >= [+] [-]`, the unary `~` and `!`, `,` and `.` for pointers, and `at`. The other intrinsics, such as `dup`, keep their meaning.

```thrust
struct Vec int x int y end
operator dup Vec v -> Vec Vec as v v end
fn main -> int as 0 end
```

Write a function instead:

```thrust
struct Vec int x int y end
fn twice Vec v -> Vec Vec as v v end
fn main -> int as addrof twice _ 0 end
```

## E0702: strict unary operator

`strict` fixes the order of the two operands of a binary operator. A unary operator has one.

```thrust
struct Vec int x int y end
operator strict ~ Vec v -> Vec as v.y v.x end
fn main -> int as 0 end
```

Remove `strict`:

```thrust
struct Vec int x int y end
operator ~ Vec v -> Vec as v.y v.x end
fn main -> int as 0 end
```

## E0703: wrong number of operands

An operator has one parameter per operand: two for a binary operator, one for `~` and `!`. `operator at` takes a container and at least one index.

```thrust
struct Vec int x int y end
operator + Vec a -> Vec as a end
fn main -> int as 0 end
```

Declare every operand:

```thrust
struct Vec int x int y end
operator + Vec a Vec b -> Vec as a.x b.x + a.y b.y + end
fn main -> int as 0 end
```

## E0704: invalid read or write operator

`,` and `.` have fixed forms: `operator , ptr T name -> T as ... end` reads a `T`, and `operator strict . T value ptr T target as ... end` writes one.

```thrust
struct Vec int x int y end
operator . Vec v ptr Vec target as end
fn main -> int as 0 end
```

Write `.` with `strict`:

```thrust
struct Vec int x int y end
operator strict . Vec v ptr Vec target as end
fn main -> int as 0 end
```

## E0705: invalid operator result

A comparison returns a `bool`, and the other operators return a value.

```thrust
struct Vec int x int y end
operator = Vec a Vec b -> int as 0 end
fn main -> int as 0 end
```

Return a `bool`:

```thrust
struct Vec int x int y end
operator = Vec a Vec b -> bool as a.x b.x = end
fn main -> int as 0 end
```

## E0706: operator defined twice

An operator has one definition for given types. Without `strict`, it also takes its operands in the other order. The compiler already defines the operators of the plain types, and of the types made from them with `type`.

```thrust
struct Vec int x int y end
operator + Vec a Vec b -> Vec as a end
operator + Vec a Vec b -> Vec as b end
fn main -> int as 0 end
```

Keep one definition:

```thrust
struct Vec int x int y end
operator + Vec a Vec b -> Vec as a end
fn main -> int as 0 end
```

## E0707: user operator in a compile time expression

An operator of the program is a function, and functions only run with the program. A compile time expression, such as a `const`, cannot use it.

```thrust
type int as Cents
operator strict * Cents price int count -> Cents as price @int count * @Cents end
const TOTAL 250 @Cents 3 * end
fn main -> int as 0 end
```

Compute the value with the plain types:

```thrust
type int as Cents
operator strict * Cents price int count -> Cents as price @int count * @Cents end
const TOTAL 250 3 * end
fn main -> int as 0 end
```

## E0708: invalid function type

A function type lists the types of the parameters, then `->` and the types of the results, then `end`.

```thrust
alias fn int -> int -> int end as Pair
fn main -> int as 0 end
```

List all the results after a single `->`:

```thrust
alias fn int -> int int end as Pair
fn main -> int as 0 end
```

## E0709: funcall without a function pointer

`funcall` calls the function whose address is on top of the stack, with the arguments below it.

```thrust
fn double int n -> int as n 2 * end
fn main -> int as 1 2 funcall end
```

Push the address of the function last:

```thrust
fn double int n -> int as n 2 * end
fn main -> int as 1 addrof double funcall end
```

## E0710: generic operator that cannot find its types

The types of `operator[T]` come from its operands, at each use. An operand names a generic struct or union, such as `Box[T]` or `ptr List[T]`: an operator on `T` alone would take every type. Each type parameter is in the type of an operand.

```thrust
struct Box[T] T value end
operator[T,U] ~ Box[T] a -> U as a.value @U end
fn main -> int as 0 end
```

Keep the parameters that the operands give:

```thrust
struct Box[T] T value end
operator[T] ~ Box[T] a -> T as a.value end
fn main -> int as 0 end
```
