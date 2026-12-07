import { describe, expect, it } from "vitest";
import { CLIENT_RULES, RateLimiter, sanitizeText } from "./server-rules";

// The TypeScript copies of the server's rules give every answer the Rust server gave
// (native/server/tests/fixtures/client-rules.json, kept current by native/server/tests/client_rules.rs).

describe("the server's rules in TypeScript", () => {
  it("store every sample name and note as the server does", () => {
    for (const { raw, max, out } of CLIENT_RULES.sanitize) expect(sanitizeText(raw, max), JSON.stringify(raw)).toBe(out);
  });

  it("let submissions through the rate limit exactly when the server does", () => {
    const { max, window_ms, steps } = CLIENT_RULES.rate_limiter;
    let now = 0;
    const limiter = new RateLimiter(max, window_ms, () => now);
    for (const { key, t, allowed } of steps) {
      now = t;
      expect(limiter.allow(key), `${key} at ${t}`).toBe(allowed);
    }
  });
});
