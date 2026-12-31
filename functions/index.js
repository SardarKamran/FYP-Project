const {onDocumentCreated} = require("firebase-functions/v2/firestore");
const {initializeApp} = require("firebase-admin/app");
const {getFirestore} = require("firebase-admin/firestore");
const {notifyNearby, sendAlert} = require("./delivery");

initializeApp();
const db = getFirestore();
const options = {region: "asia-south1", maxInstances: 5, retry: true};
function trigger(document, handle) {
  return onDocumentCreated({...options, document}, event => {
    if (event.data && Date.now() - Date.parse(event.time) <= 3600000) {
      return handle(db, event.data.ref);
    }
  });
}

exports.notifyNearbyWorkers = trigger("jobs/{jobId}", notifyNearby);
exports.sendLabourAlert = trigger("notifications/{id}", sendAlert);
