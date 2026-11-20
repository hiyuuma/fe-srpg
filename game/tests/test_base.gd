class_name TestBase
extends RefCounted
## Minimal assertion harness shared by all test files.

var passed: int = 0
var failed: int = 0
var failures: Array[String] = []

func ok(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		failures.append(msg)
		push_error("FAIL: " + msg)

func eq(actual, expected, msg: String = "") -> void:
	ok(actual == expected, "%s (expected %s, got %s)" % [msg, str(expected), str(actual)])

func report(name: String) -> void:
	if failed == 0:
		print("  %s: %d passed" % [name, passed])
	else:
		print("  %s: %d passed, %d FAILED" % [name, passed, failed])
		for f in failures:
			print("    - " + f)
