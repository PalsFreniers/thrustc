# Bindings

## let and peek

```text
let <type> <name> … in <body> end
peek <type> <name> … in <body> end
```

`let` takes values from the stack and gives them names, and `peek` names them without removing them. As for parameters, the last name takes the top of the stack. A name pushes its value again each time it is used. Bindings exist until the `end`, and a binding can hide a parameter or an outer binding of the same name.

@example let_peek

## Types of bindings

A type is a strict constraint: the value must convert implicitly to it, then it takes that type. `any` keeps the type that the value has, which `istype` can test. A struct takes one value, or the values of its members, and `p.x` pushes one member.

@example bindings_any

## Addresses of bindings

`addrof <name>` copies the binding in the frame of the function, once, and pushes the address of the copy as a `ptr T`. The binding is then read from the copy, so the writes made through the address are seen. `addrof <name>.<member>` gives the address of a member. This works for parameters and for bindings of any type, `any` included.

@example binding_address
