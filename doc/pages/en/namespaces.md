# Namespaces

## Declaring

```text
namespace <name> <declarations> end
```

names the declarations it holds `<name>::<declaration>`: in the namespace `geo`, `fn norm` declares `geo::norm`. Every declaration can be in a namespace: functions, `extern`, structs, unions, enums, `type`, `alias`, constants, macros, global `alloc` and generics. Namespaces nest, `geo::grid` is the namespace `grid` inside `geo`, and a namespace can be opened again later, in the same file or in another one. A namespace is closed with `end` in the file that opens it; a file included with `addin` starts outside of any namespace.

@example namespaces

Inside a namespace, its names and those of the namespaces around it are written without their prefix: `square` in `geo` is `geo::square`. A name is looked for from the innermost namespace to the global names, so a declaration of a namespace hides a global one of the same name. Where a type is written, only the types count: a function `str` of a namespace does not hide the type `str`. The other names are written in full, such as `geo::norm`; `geo::Point`, `geo::Mode::READ`, `geo::max[int]`, `,geo::Point.x` and `@geo::Point` work like the names without a namespace.

A function is named with its namespace in the LLVM IR, `geo::norm`. An `extern` keeps the name of its C function: `extern puts` in `libc` is written `libc::puts`, and is `puts` for the linker.

## use

```text
use <namespace>
use <namespace> as <alias>
```

`use geo` lets the code write the names of `geo` without their prefix. The names of the namespaces around come first, then the global names, then those of the namespaces opened with `use`; a name found in two namespaces opened with `use` is an error, and is written in full. `use geo::grid as g` names the namespace `g` instead: `g::cells` is `geo::grid::cells`. A `use` lasts until the `end` of the namespace where it is written, or else until the end of its file: it does not reach the files that include it or that it includes. The instances of a generic see the `use` and the namespaces of its declaration.

## private

`private` before a declaration of a namespace makes it seen only by the code of that namespace and of the namespaces inside it. `use` does not open the private names. The instances of a generic of the namespace can use them, wherever they are instantiated.
