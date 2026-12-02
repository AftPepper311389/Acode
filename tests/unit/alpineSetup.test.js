import { spawnSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { expect, test } from "vitest";

const script = readFileSync(
	new URL(
		"../../platforms/android/app/src/main/assets/init-alpine.sh",
		import.meta.url,
	),
	"utf8",
);

test("Arch Linux ARM bootstrap is valid POSIX shell", () => {
	const result = spawnSync("sh", ["-n"], {
		input: script,
		encoding: "utf8",
	});
	expect(result.status, result.stderr).toBe(0);
});

test("Android bootstrap validates Arch rootfs without automatic package operations", () => {
	expect(script).toContain("command -v pacman");
	expect(script).toContain('"$ALPINE_ROOT/etc/pacman.conf"');
	expect(script).toContain("Installation is intentionally");
	expect(script).toContain("Users manage packages from the shell");
	expect(script).not.toMatch(/^\s*pacman-key\s+--(?:init|populate)\b/m);
	expect(script).not.toMatch(/^\s*pacman\s+-S(?:y|yu|\s)/m);
	expect(script).toContain("Welcome to Arch Linux ARM in Acode!");
	expect(script).toContain("apk compatibility layer (pacman backend)");
});

test("legacy Alpine-named bridge paths remain available to plugins", () => {
	expect(script).toContain("ALPINE_ROOT=${ALPINE_ROOT:-$PREFIX/alpine}");
	expect(script).toContain('"$PREFIX/axs" -c "bash --rcfile /initrc -i"');
	expect(script).toContain("OSC escape sequences");
});
