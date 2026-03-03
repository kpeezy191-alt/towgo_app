const {onRequest} = require("firebase-functions/https");
const logger = require("firebase-functions/logger");
const admin = require("firebase-admin");

admin.initializeApp();

// Example hello world function
exports.helloWorld = onRequest((req, res) => {
  logger.info("Hello logs!", {structuredData: true});
  res.send("Hello from Firebase!");
});

// Send FCM notification to driver
exports.sendNotificationToDriverNow = onRequest(async (req, res) => {
  try {
    const {deviceToken, rideRequestId, destinationAddress} = req.body;

    if (!deviceToken || !rideRequestId || !destinationAddress) {
      return res.status(400).send("Missing required fields.");
    }

    const message = {
      notification: {
        title: "New Trip Request",
        body: `Destination Address:\n${destinationAddress}`,
      },
      data: {
        click_action: "FLUTTER_NOTIFICATION_CLICK",
        id: "1",
        status: "done",
        rideRequestId: rideRequestId,
      },
      token: deviceToken,
    };

    const response = await admin.messaging().send(message);

    logger.info("Notification sent successfully:", response);
    return res.status(200).send("Notification sent successfully.");
  } catch (error) {
    logger.error("Error sending notification:", error);
    return res.status(500).send(error.toString());
  }
});