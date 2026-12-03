// Beispieltest – ausführen: npm test (oder: ki test <projekt>)
import { test } from "node:test";
import assert from "node:assert/strict";

test("Rechnen geht", () => {
  assert.equal(1 + 1, 2);
});
