# Standard library

The files of `addin "std/<module>"` that come with the compiler, in the namespace `std`. `std.thrt` includes every module but `std/testing` and `std/crt`, the start of the program, that the compiler adds to every executable; `std/<module>.thrt` includes the files of `std/<module>/`, which can also be included one at a time. `install.sh` copies them to `build/lib`, next to `build/thrust`; with a prefix, such as `./install.sh ~/.local`, also to `<prefix>/lib/thrust`.

`std/sys/error.thrt` was generated from the `errno` headers of Linux (`/usr/include/asm-generic/errno*.h`) and the texts of `strerror`.
