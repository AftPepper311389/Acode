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

test("Android terminal bootstrap uses pacman and official Arch ARM keyring", () => {
	expect(script).toContain("command -v pacman");
	expect(script).toContain("pacman-key --populate archlinuxarm");
	expect(script).toContain("pacman -Sy --noconfirm");
	expect(script).toContain("pacman -S --needed --noconfirm");
	expect(script).toContain("pacman -Syu");
	expect(script).toContain("Welcome to Arch Linux ARM in Acode!");
	expect(script).toContain("apk compatibility layer (pacman backend)");
	expect(script).toContain("pacman -S --needed --noconfirm");
});

test("legacy Alpine-named bridge paths remain available to plugins", () => {
	expect(script).toContain("ALPINE_ROOT=${ALPINE_ROOT:-$PREFIX/alpine}");
	expect(script).toContain('"$PREFIX/axs" -c "bash --rcfile /initrc -i"');
	expect(script).toContain("OSC escape sequences");
});
