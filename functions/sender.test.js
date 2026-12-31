const {test} = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const {journal, processDoc} = require("./local-sender");

function ledger(t) {
  const folder = fs.mkdtempSync(path.join(os.tmpdir(), "labourlink-"));
  t.after(() => fs.rmSync(folder, {recursive: true}));
  return path.join(folder, "state.json");
}

test("First run ignores old alerts and restart does not repeat deliveries", async t => {
  const file = ledger(t);
  const first = journal(file, 1000);
  let count = 0;
  const send = async () => count++;
  await first.once("history", 999, send);
  await Promise.all([first.once("current", 1200, send), first.once("current", 1200, send)]);
  const second = journal(file, 1500);
  await second.once("current", 1200, send);
  assert.equal(count, 1);
  await second.once("while stopped", 1300, send);
  assert.equal(count, 2);
  assert.ok(!fs.readFileSync(file, "utf8").includes("current"));
});
test("An unsuccessful attempt can retry", async t => {
  const state = journal(ledger(t), 1);
  await assert.rejects(state.once("a", 2, async () => { throw Error("offline"); }));
  let delivered = false;
  await state.once("a", 2, async () => { delivered = true; });
  assert.ok(delivered);
});
test("Old alerts expire and already read alerts skip device lookup", async t => {
  const state = journal(ledger(t), 1);
  let reads = 0;
  const doc = {createTime:{toMillis:()=>100}, ref:{path:"notifications/id",
    parent:{id:"notifications"}, get:async () => { reads++; return {data:()=>({read:true})}; }}};
  await processDoc({}, doc, state, ()=>4000000);
  assert.equal(reads, 0);
  await processDoc({}, doc, state, ()=>500);
  assert.equal(reads, 1);
});
