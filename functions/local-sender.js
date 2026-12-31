// Run on one trusted computer. No incoming ports or deployed functions required.
const fs = require("node:fs");
const path = require("node:path");
const os = require("node:os");
const net = require("node:net");
const {createHash} = require("node:crypto");
const {setTimeout: sleep} = require("node:timers/promises");
const {initializeApp, applicationDefault} = require("firebase-admin/app");
const {getFirestore, Timestamp} = require("firebase-admin/firestore");
const {notifyNearby, sendAlert} = require("./delivery");

const hour = 3600000;
const hash = value => createHash("sha256").update(value).digest("hex");

function journal(file, now) {
  const previous = fs.existsSync(file) ? JSON.parse(fs.readFileSync(file, "utf8")) : {};
  const start = Math.max(previous.start ?? now, now - hour);
  const done = new Map((previous.done ?? []).filter(([, time]) => time >= start));
  const active = new Map();
  function save() {
    fs.writeFileSync(file + ".tmp", JSON.stringify({start, done: [...done]}), {mode: 0o600});
    fs.renameSync(file + ".tmp", file);
  }
  save();
  function once(key, time, action) {
    const id = hash(key);
    if (time < start || done.has(id)) return Promise.resolve();
    if (active.has(id)) return active.get(id);
    const task = Promise.resolve().then(action).then(() => {
      done.set(id, time);
      save();
    }).finally(() => active.delete(id));
    active.set(id, task);
    return task;
  }
  return {start, once};
}

async function processDoc(db, doc, state, now = Date.now) {
  const created = doc.createTime.toMillis();
  const key = doc.ref.path + ":" + created;
  if (created < state.start || now() - created > hour) return;
  await state.once(key, created, async () => {
    for (let delay = 2000; ; delay = Math.min(delay * 2, 60000)) {
      try {
        if (doc.ref.parent.id === "jobs") {
          await notifyNearby(db, doc.ref);
        } else {
          await sendAlert(db, doc.ref, (token, send) =>
            state.once(key + ":" + token, created, send));
        }
        return;
      } catch (error) {
        if (now() + delay - created >= hour) throw error;
        console.warn("Retrying delivery", error.code || "temporary error");
        await sleep(delay);
      }
    }
  });
}

async function start() {
  const folder = path.join(process.env.APPDATA || os.homedir(), "LabourLink");
  const credentials = path.join(folder, "firebase-admin.json");
  if (!process.env.GOOGLE_APPLICATION_CREDENTIALS && fs.existsSync(credentials)) {
    process.env.GOOGLE_APPLICATION_CREDENTIALS = credentials;
  }
  const projectId = "labourapp-e581f";
  const app = initializeApp({projectId, credential: applicationDefault()});
  const db = getFirestore(app);
  // Use a server read time so the first run ignores historical job posts.
  const probe = await db.collection("notifications").limit(1).get();
  await db.collection("jobs").limit(1).get();
  if (process.argv.includes("--check")) {
    const {getMessaging} = require("firebase-admin/messaging");
    const {messageFor} = require("./alerts");
    const {token, ...payload} = messageFor("", "check", "bid");
    await getMessaging(app).send({...payload, topic: "labourlink-dry-run"}, true);
    console.log("Firestore connected and FCM validation passed. No alerts sent.");
    await db.terminate();
    return;
  }
  fs.mkdirSync(folder, {recursive: true});
  const lock = net.createServer(socket => socket.destroy());
  const address = process.platform === "win32"
    ? "\\\\.\\pipe\\labourlink-local-push"
    : path.join(folder, "sender.sock");
  lock.on("error", err => {
    console.error("Cannot start a second sender", err.code);
    process.exit(1);
  });
  lock.listen(address, () => {
    require("./deadlines").watchDeadlines(db);
    const state = journal(path.join(folder, "delivery.json"), probe.readTime.toMillis());
    for (const name of ["jobs", "notifications"]) {
      const query = db.collection(name).where("createdAt", ">=", Timestamp.fromMillis(state.start));
      let ready = false;
      query.onSnapshot(snapshot => {
        if (!ready) console.log("Listening for", name);
        ready = true;
        for (const change of snapshot.docChanges()) {
          if (change.type !== "added") continue;
          processDoc(db, change.doc, state).catch(err =>
            console.error("Delivery failed", err.code || err.name));
        }
      }, err => {
        console.error("Listener stopped. Restart sender.", err.code);
        process.exit(1);
      });
    }
  });
}

if (require.main === module) {
  start().catch(err => {
    console.error("Sender could not connect.", err.code || err.name,
      "Check Firebase Admin credentials and network access. See NOTIFICATIONS.md.");
    process.exit(1);
  });
}
module.exports = {journal, processDoc};
