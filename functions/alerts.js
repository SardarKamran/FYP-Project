const {createHash} = require("node:crypto");

function validId(id) {
  return typeof id === "string" && id.length > 0 && !id.includes("/");
}
function nearbyId(job, worker) {
  return createHash("sha256").update(JSON.stringify([job, worker])).digest("hex");
}
function validPoint(p) {
  return p && Number.isFinite(p.latitude) && Math.abs(p.latitude) <= 90 &&
      Number.isFinite(p.longitude) && Math.abs(p.longitude) <= 180;
}
function matches(job, id, worker) {
  if (job.status !== "open" || job.customerId === id ||
      worker.workerProfileCompleted !== true ||
      (worker.availability ?? "Available") !== "Available" ||
      !Array.isArray(worker.skills) || !worker.skills.includes(job.service)) return false;
  const a = job.servicePoint, b = worker.servicePoint;
  if (!validPoint(a) || !validPoint(b)) return false;
  const rad = Math.PI / 180;
  const h = Math.sin((a.latitude - b.latitude) * rad / 2) ** 2 +
      Math.cos(a.latitude * rad) * Math.cos(b.latitude * rad) *
      Math.sin((a.longitude - b.longitude) * rad / 2) ** 2;
  return 12742 * Math.asin(Math.sqrt(Math.min(1, h))) <= 10;
}

function messageFor(token, id, type) {
  const titles = new Map([
    ["deadlineChanged","Bidding deadline changed"], ["deadlineReminder","Bidding closes soon"],
    ["nearby", "New matching job nearby"], ["bid", "New bid received"],
    ["accepted", "Bid accepted"], ["rejected", "Bid declined"],
    ["completed", "Job completed"], ["cancelled", "Job cancelled"],
    ["review", "New review received"], ["chat", "New message"],
  ]);
  return {
    token, data: {alertId: id},
    notification: {title: "LabourLink", body: titles.get(type) || "New activity"},
    android: {priority: "high", ttl: 3600000, notification: {
      tag: id, channelId: "labourlink_jobs", sound: "default", defaultVibrateTimings: true,
    }},
    webpush: {headers: {Urgency: "high", TTL: "3600"},
      notification: {tag: id, icon: "/icons/Icon-192.png", vibrate: [180, 80, 180]}},
  };
}
module.exports = {matches, messageFor, nearbyId, validId};
