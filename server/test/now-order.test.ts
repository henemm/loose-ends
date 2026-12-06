// "Now" in the app's own order (#1046, Epic #1042 S3): the transcript's optional now.order decides the row order
// of get_now and get_view now; without it the groups decide, as before.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import pg from "pg";
import { Client, StreamableHTTPClientTransport } from "@modelcontextprotocol/client";
import { migrate } from "../src/migrate.ts";
import { checkTranscript, putTranscript } from "../src/transcripts.ts";
import { mcpHandler } from "../src/mcp.ts";
import { freshPool } from "./db.ts";

type Doc = Record<string, any>;
type T = Parameters<typeof freshPool>[0];

const migrations = join(import.meta.dirname, "../migrations");
const contractPath = join(import.meta.dirname, "../../docs/reference/claude-abschrift-vertrag.md");
const fakeID = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, "0")}`;

function example(): Doc {
  const blocks = [...readFileSync(contractPath, "utf8").matchAll(/```json\n([\s\S]*?)\n```/g)];
  return JSON.parse(blocks[0][1]);
}
const changed = (change: (copy: Doc) => void): Doc => { const copy = example(); change(copy); return copy; };

async function connect(t: T, pool: pg.Pool): Promise<Client> {
  const handler = mcpHandler(pool);
  const authInfo = { token: "test", clientId: "test", scopes: [], extra: { account: "henning" } };
  const transport = new StreamableHTTPClientTransport(new URL("http://mcp.test/mcp"), {
    fetch: (url, init) => handler.fetch(new Request(url, init), { authInfo }),
  });
  const client = new Client({ name: "test", version: "1" });
  await client.connect(transport);
  t.after(async () => { await client.close(); await handler.close(); });
  return client;
}

async function rowsOf(t: T, doc: Doc, tool: "get_now" | "get_view" = "get_now"): Promise<Doc[]> {
  const pool = await freshPool(t);
  await migrate(pool, migrations);
  await putTranscript(pool, "henning", doc);
  const client = await connect(t, pool);
  const result: Doc = await client.callTool({ name: tool, arguments: tool === "get_view" ? { view: "now" } : {} });
  return JSON.parse(result.content[0].text).rows;
}

// Mulberry32: a fixed seed gives the same cases on every run.
function seeded(seed: number): () => number {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let z = a;
    z = Math.imul(z ^ (z >>> 15), z | 1);
    z ^= z + Math.imul(z ^ (z >>> 7), z | 61);
    return ((z ^ (z >>> 14)) >>> 0) / 4294967296;
  };
}
const shuffled = <X>(items: X[], random: () => number): X[] => {
  const copy = [...items];
  for (let i = copy.length - 1; i > 0; i--) {
    const j = Math.floor(random() * (i + 1));
    [copy[i], copy[j]] = [copy[j], copy[i]];
  }
  return copy;
};

// A doc with three groups and an order that crosses them: lined first, then today, then waiting, then today.
const mixed = () => changed((d) => {
  d.now = {
    knaeuel: fakeID(9),
    today: [fakeID(1), fakeID(2)], lined: [fakeID(3)], waiting: [fakeID(4)],
    order: [fakeID(3), fakeID(1), fakeID(4), fakeID(2)],
  };
});

test("AC-3: now.order as a list of ids is accepted", () => {
  checkTranscript(mixed());
  checkTranscript(changed((d) => { d.now.order = []; }));
});

test("AC-3: now.order in another form is refused with its path", () => {
  for (const [label, value, path] of [
    ["kein Array", "x", "now.order"],
    ["keine id", ["nicht-uuid"], "now.order[0]"],
    ["Zahl", [7], "now.order[0]"],
  ] as const) {
    assert.throws(() => checkTranscript(changed((d) => { d.now.order = value; })),
      (e: Error) => e.message.startsWith(`Abschrift ungültig: ${path}: `), label);
  }
});

test("AC-4: get_now and get_view now follow now.order, the Knäuel first, each row keeps its group", async (t) => {
  const expected = [[fakeID(9), "knaeuel"], [fakeID(3), "lined"], [fakeID(1), "today"], [fakeID(4), "waiting"], [fakeID(2), "today"]];
  for (const tool of ["get_now", "get_view"] as const) {
    await t.test(tool, async (t) => {
      const rows = await rowsOf(t, mixed(), tool);
      assert.deepEqual(rows.map((row) => [row.id, row.group]), expected);
    });
  }
});

test("AC-4: duplicates in order are dropped, group ids missing from order follow in group order", async (t) => {
  const doc = mixed();
  doc.now.order = [fakeID(4), fakeID(4), fakeID(2)];
  const rows = await rowsOf(t, doc);
  assert.deepEqual(rows.map((row) => row.id), [fakeID(9), fakeID(4), fakeID(2), fakeID(1), fakeID(3)]);
});

test("AC-4: an id of order in no group stands without group; the Knäuel in order is not repeated", async (t) => {
  const doc = mixed();
  doc.now.order = [fakeID(9), fakeID(7), fakeID(3), fakeID(1), fakeID(4), fakeID(2)];
  const rows = await rowsOf(t, doc);
  assert.deepEqual(rows.map((row) => row.id), [fakeID(9), fakeID(7), fakeID(3), fakeID(1), fakeID(4), fakeID(2)]);
  const stray = rows.find((row) => row.id === fakeID(7))!;
  assert.equal(stray.group, undefined);
});

test("AC-4: without now.order the rows stand as before: Knäuel, today, lined, waiting", async (t) => {
  const doc = mixed();
  delete doc.now.order;
  const rows = await rowsOf(t, doc);
  assert.deepEqual(rows.map((row) => row.id), [fakeID(9), fakeID(1), fakeID(2), fakeID(3), fakeID(4)]);
});

test("AC-5/AC-6: for random groups and orders every group id stands once, order's ids in order's sequence", async (t) => {
  const random = seeded(1046);
  const pool = await freshPool(t);
  await migrate(pool, migrations);
  const client = await connect(t, pool);
  for (let round = 0; round < 60; round++) {
    const ids = Array.from({ length: Math.floor(random() * 10) }, (_, i) => fakeID(100 * round + i + 1));
    const groups: Doc = { today: [], lined: [], waiting: [] };
    for (const id of ids) groups[["today", "lined", "waiting"][Math.floor(random() * 3)]].push(id);
    const full = random() < 0.5;
    const order = shuffled(ids, random).filter(() => full || random() < 0.6);
    const knaeuel = random() < 0.5 ? fakeID(100 * round + 99) : undefined;
    const doc = changed((d) => {
      d.generatedAt = new Date(Date.UTC(2026, 2, 12, 10, 0, round)).toISOString().replace(".000", "");
      d.now = { ...(knaeuel === undefined ? {} : { knaeuel }), ...groups, order };
    });
    await putTranscript(pool, "henning", doc);
    const result: Doc = await client.callTool({ name: "get_now", arguments: {} });
    const got: string[] = JSON.parse(result.content[0].text).rows.map((row: Doc) => row.id);
    const under = knaeuel === undefined ? got : got.slice(1);
    if (knaeuel !== undefined) assert.equal(got[0], knaeuel, `round ${round}`);
    assert.deepEqual([...under].sort(), [...ids].sort(), `round ${round}: every group id once`);
    assert.deepEqual(under.slice(0, order.length), order, `round ${round}: order first, in its sequence`);
    if (full) assert.deepEqual(under, order, `round ${round}: a full order is the whole list`);
  }
});
