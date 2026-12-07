/**
 * The server's rules that the clients keep copies of, for the tests of those copies: the display
 * name rules, the submission rate, the method length. The numbers and the expected answers come
 * from native/server/tests/fixtures/client-rules.json, which a Rust test keeps equal to the Rust
 * server's own rules (native/server/tests/client_rules.rs). sanitizeText and RateLimiter are the
 * same rules in TypeScript, so that a client's copy can be compared on inputs of its own tests;
 * server-rules.test.ts checks them against every answer in that file.
 */
import { readFileSync } from "node:fs";
import { resolve } from "node:path";

interface ClientRules {
  max_name_length: number;
  max_note_length: number;
  submissions_per_minute: number;
  space_method_length: number;
  sanitize: { raw: string; max: number; out: string }[];
  rate_limiter: { max: number; window_ms: number; steps: { key: string; t: number; allowed: boolean }[] };
}

export const CLIENT_RULES: ClientRules = JSON.parse(
  readFileSync(resolve(import.meta.dirname, "../native/server/tests/fixtures/client-rules.json"), "utf8"),
);

export const MAX_NAME_LENGTH = CLIENT_RULES.max_name_length;
export const MAX_NOTE_LENGTH = CLIENT_RULES.max_note_length;
export const SUBMISSIONS_PER_MINUTE = CLIENT_RULES.submissions_per_minute;
export const SPACE_METHOD_LENGTH = CLIENT_RULES.space_method_length;

/**
 * Display text from an untrusted string, as the server stores it: control characters, invisible
 * direction marks and angle brackets removed, white space collapsed, the length capped in UTF-16
 * units. A cut through a surrogate pair (an emoji, say) leaves half a character, which the Rust
 * server stores as U+FFFD.
 */
export function sanitizeText(raw: string, maxLength: number): string {
  return raw
    .normalize("NFC")
    .replace(/[\u0000-\u001f\u007f-\u009f​-‏‪-‮⁦-⁩<>]/g, " ")
    .replace(/\s+/g, " ")
    .trim()
    .slice(0, maxLength)
    .replace(/[\ud800-\udbff](?![\udc00-\udfff])|(?<![\ud800-\udbff])[\udc00-\udfff]/g, "\ufffd")
    .trim();
}

/** The server's fixed-window rate limiter: at most `max` hits per key in a window that starts at its first hit. */
export class RateLimiter {
  private hits = new Map<string, { count: number; resetAt: number }>();

  constructor(
    private max: number,
    private windowMs: number,
    private now: () => number = Date.now,
  ) {}

  /** Records one hit; returns false when the key is over its limit. */
  allow(key: string): boolean {
    const t = this.now();
    const h = this.hits.get(key);
    if (!h || h.resetAt <= t) {
      this.hits.set(key, { count: 1, resetAt: t + this.windowMs });
      return true;
    }
    h.count++;
    return h.count <= this.max;
  }
}
