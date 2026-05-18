const functions = require("firebase-functions");
const admin = require("firebase-admin");

admin.initializeApp();

const db = admin.firestore();
const twilio = require("twilio");

const twilioClient = twilio(
  process.env.TWILIO_ACCOUNT_SID,
  process.env.TWILIO_AUTH_TOKEN
);
const twilioPhone = process.env.TWILIO_PHONE_NUMBER;

exports.onFallEventCreated = functions.firestore
  .document("fall_events/{eventId}")
  .onCreate(async (snap, context) => {
    const fallEvent = snap.data();
    console.log("New fall event:", fallEvent);

    const patientId = fallEvent.patientId;
    const patientName = fallEvent.patientName || "Patient";
    const timestamp = fallEvent.timestamp
      ? new Date(fallEvent.timestamp._seconds * 1000).toLocaleTimeString()
      : new Date().toLocaleTimeString();

    const linksSnapshot = await db
      .collection("patient_caregiver_links")
      .where("patientId", "==", patientId)
      .get();

    if (linksSnapshot.empty) {
      console.log("No caregivers linked to patient:", patientId);
      return null;
    }

    for (const linkDoc of linksSnapshot.docs) {
      const caregiverId = linkDoc.data().caregiverId;
      const caregiverDoc = await db.collection("users").doc(caregiverId).get();
      if (!caregiverDoc.exists) continue;

      const caregiver = caregiverDoc.data();
      console.log("Notifying caregiver:", caregiver.name);

      if (caregiver.fcmToken) {
        try {
          await admin.messaging().send({
            token: caregiver.fcmToken,
            notification: {
              title: "Fall Alert!",
              body: `${patientName} has fallen at ${timestamp}. Immediate attention needed.`,
            },
            android: { priority: "high" },
          });
          console.log("FCM sent to", caregiver.name);
        } catch (err) {
          console.error("FCM error:", err.message);
        }
      }

      if (caregiver.phone && twilioPhone) {
        try {
          await twilioClient.messages.create({
            body: `FALL ALERT: ${patientName} has fallen at ${timestamp}. Immediate attention needed.`,
            from: twilioPhone,
            to: caregiver.phone,
          });
          console.log("SMS sent to", caregiver.name);
        } catch (err) {
          console.error("SMS error:", err.message);
        }
      }
    }

    await snap.ref.update({ notificationSent: true });
    console.log("Fall event notification process complete");
    return null;
  });
