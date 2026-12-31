const {FieldValue} = require("firebase-admin/firestore");
const {getMessaging} = require("firebase-admin/messaging");
const {matches, messageFor, nearbyId, validId} = require("./alerts");

async function notifyNearby(db, ref) {
  const job = (await ref.get()).data();
  if (job?.biddingMinutes && require("./deadlines").endsAt(job)<=Date.now()) return;
  if (!job || job.status !== "open" || !job.service || !job.servicePoint ||
      !validId(job.customerId)) return;
  const workers = db.collection("users").where("skills", "array-contains", job.service)
      .select("workerProfileCompleted", "availability", "servicePoint", "skills");
  const writer = db.bulkWriter();
  const pending = [];
  try {
    for await (const worker of workers.stream()) {
      if (!matches(job, worker.id, worker.data())) continue;
      const note = db.collection("notifications").doc(nearbyId(ref.id, worker.id));
      pending.push(writer.create(note, {
        userId: worker.id, jobId: ref.id, type: "nearby",
        title: "New job nearby", message: "A job within 10 km matches your skills.",
        read: false, createdAt: FieldValue.serverTimestamp(),
      }).catch(err => err.code === 6 ? null : err));
    }
  } finally {
    await writer.close();
  }
  const error = (await Promise.all(pending)).find(Boolean);
  if (error) throw error;
}

async function sendAlert(db, note, deliver = (_, send) => send()) {
  const alert = (await note.get()).data();
  if (!alert || alert.read || !validId(alert.userId)) return;
  const devices = await db.collection("users").doc(alert.userId).collection("devices").get();
  const tokens = new Map();
  for (const doc of devices.docs) {
    const token = doc.get("token");
    if (typeof token === "string" && token) tokens.set(token, doc.ref);
  }
  await Promise.all(Array.from(tokens, async ([token, ref]) => {
    try {
      await deliver(token, () => getMessaging().send(messageFor(token, note.id, alert.type)));
    } catch (err) {
      if (["messaging/registration-token-not-registered", "messaging/invalid-registration-token"].includes(err.code)) {
        await db.runTransaction(async tx => {
          const current = await tx.get(ref);
          if (current.get("token") === token) tx.delete(ref);
        });
      } else {
        console.error("Push delivery failed", err.code);
        throw err;
      }
    }
  }));
}

module.exports = {notifyNearby, sendAlert};
