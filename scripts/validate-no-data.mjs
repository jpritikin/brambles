#!/usr/bin/env node
// Fails if study data (databases, dumps, secrets, cohort files) is tracked by git.

import { execFileSync } from "node:child_process";

const FORBIDDEN = [
  [/\.(sqlite3?|db)$/, "database file"],
  [/\.sql$/, "SQL dump (only numbered files in study/worker/migrations are allowed)", /^study\/worker\/migrations\/\d{4}_\w+\.sql$/],
  [/(^|\/)\.dev\.vars/, "secrets file"],
  [/(^|\/)\.wrangler\//, "wrangler local state"],
  [/(^|\/)(cohorts|study-snapshots)\//, "study data directory"],
];

let tracked;
try {
  tracked = execFileSync("git", ["ls-files"], { encoding: "utf8" }).split("\n").filter(Boolean);
} catch {
  console.warn("validate-no-data: git unavailable, skipping");
  process.exit(0);
}

const violations = tracked.flatMap((file) =>
  FORBIDDEN.filter(([pattern, , allowed]) => pattern.test(file) && !allowed?.test(file)).map(([, reason]) => `${file}: ${reason}`));

if (violations.length) {
  console.error(`Study data must not be tracked:\n  ${violations.join("\n  ")}`);
  process.exit(1);
}
console.log(`validate-no-data: ${tracked.length} tracked files OK`);
