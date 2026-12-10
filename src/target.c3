module thrust;
import std::io, std::core::env;

enum Arch : char
{
	X86,
	X64,
	AARCH64,
	RISCV32,
	RISCV64,
	OTHER,
}

struct Target
{
	String name;
	Arch   arch;
	String arch_name;
	String os;
	int    bits;
	bool   linux;
}

const Target[] TARGETS = {
	{ "android-aarch64", AARCH64, "aarch64", "android", 64, false },
	{ "android-x86_64", X64, "x64", "android", 64, false },
	{ "elf-aarch64", AARCH64, "aarch64", "none", 64, false },
	{ "elf-riscv32", RISCV32, "riscv32", "none", 32, false },
	{ "elf-riscv64", RISCV64, "riscv64", "none", 64, false },
	{ "elf-x86", X86, "x86", "none", 32, false },
	{ "elf-x64", X64, "x64", "none", 64, false },
	{ "elf-xtensa", OTHER, "xtensa", "none", 32, false },
	{ "elf-avr", OTHER, "avr", "none", 16, false },
	{ "freebsd-x86", X86, "x86", "freebsd", 32, false },
	{ "freebsd-x64", X64, "x64", "freebsd", 64, false },
	{ "ios-aarch64", AARCH64, "aarch64", "ios", 64, false },
	{ "ios-aarch64-sim", AARCH64, "aarch64", "ios", 64, false },
	{ "ios-x64-sim", X64, "x64", "ios", 64, false },
	{ "linux-aarch64", AARCH64, "aarch64", "linux", 64, true },
	{ "linux-riscv32", RISCV32, "riscv32", "linux", 32, true },
	{ "linux-riscv64", RISCV64, "riscv64", "linux", 64, true },
	{ "linux-x86", X86, "x86", "linux", 32, true },
	{ "linux-x64", X64, "x64", "linux", 64, true },
	{ "macos-aarch64", AARCH64, "aarch64", "macos", 64, false },
	{ "macos-x64", X64, "x64", "macos", 64, false },
	{ "mcu-x86", X86, "x86", "none", 32, false },
	{ "mingw-x64", X64, "x64", "windows", 64, false },
	{ "netbsd-aarch64", AARCH64, "aarch64", "netbsd", 64, false },
	{ "netbsd-x86", X86, "x86", "netbsd", 32, false },
	{ "netbsd-x64", X64, "x64", "netbsd", 64, false },
	{ "openbsd-x86", X86, "x86", "openbsd", 32, false },
	{ "openbsd-x64", X64, "x64", "openbsd", 64, false },
	{ "wasm32", OTHER, "wasm32", "none", 32, false },
	{ "wasm64", OTHER, "wasm64", "none", 64, false },
	{ "emscripten", OTHER, "wasm32", "emscripten", 32, false },
	{ "windows-aarch64", AARCH64, "aarch64", "windows", 64, false },
	{ "windows-x64", X64, "x64", "windows", 64, false },
};

fn Target* find_target(String name)
{
	foreach (&target : TARGETS) if (target.name == name) return target;
	return null;
}

fn String host_target_name()
{
	$switch (env::ARCH_TYPE):
		$case X86_64: return "linux-x64";
		$case AARCH64: return "linux-aarch64";
		$case X86: return "linux-x86";
		$case RISCV64: return "linux-riscv64";
		$case RISCV32: return "linux-riscv32";
		$default: return "";
	$endswitch
}

fn void print_targets()
{
	io::printn("Available targets:");
	foreach (target : TARGETS) io::printfn("   %s", target.name);
}
