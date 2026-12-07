import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { describe, expect, it } from "vitest";
import { registry } from "../src/index";

// The server's API page (native/server/data/docs.json, which native/server/src/docs.rs renders)
// lists the search methods a submission may name: exactly the ones registered here.

describe("the API page", () => {
  it("lists exactly the registered search methods, in their order", () => {
    const docs = JSON.parse(readFileSync(resolve(import.meta.dirname, "../../../native/server/data/docs.json"), "utf8"));
    const listed = (docs.methods as [string, string][]).map(([name]) => name);
    expect(listed).toEqual(registry.list().map((m) => m.name));
  });
});
