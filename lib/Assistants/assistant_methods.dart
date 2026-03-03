import 'dart:convert';

import 'package:firebase_database/firebase_database.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:towgo_app/Assistants/request_assistant.dart';
import 'package:towgo_app/global/global.dart';
import 'package:towgo_app/global/maps_key.dart';
import 'package:towgo_app/infoHandler/app_info.dart';
import 'package:towgo_app/models/direction_details_info.dart';
import 'package:towgo_app/models/directions.dart';
import 'package:towgo_app/models/user_model.dart';
import 'package:geocoding/geocoding.dart';
import 'package:http/http.dart' as http;

class AssistantMethods {
  static void readCurrentOnlineUserInfo() async {
    currentUser = firebaseAuth.currentUser;
    DatabaseReference userRef = FirebaseDatabase.instance
        .ref()
        .child("users")
        .child(currentUser!.uid);

    userRef.once().then((snap) {
      if (snap.snapshot.value != null) {
        userModelCurrentInfo = UserModel.fromSnapshot(snap.snapshot);
      }
    });
  }

  static Future<String> reverseGeocodePosition(
    Position position,
    context,
  ) async {
    String humanReadableAddress = "";

    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      Placemark place = placemarks[0];

      humanReadableAddress =
          "${place.name ?? ''} ${place.street ?? ''}, ${place.locality ?? ''}, ${place.country ?? ''}"
              .trim();

      Directions userPickUpAddress = Directions();
      userPickUpAddress.locationLatitude = position.latitude;
      userPickUpAddress.locationLongitude = position.longitude;
      userPickUpAddress.locationName = humanReadableAddress;

      Provider.of<AppInfo>(
        context,
        listen: false,
      ).updatePickUpLocationAddress(userPickUpAddress);
    } catch (e) {
      print("Reverse geocoding error: $e");
    }

    return humanReadableAddress;
  }

  static Future<DirectionDetailsInfo> obtainOriginToDestinationDirectionDetails(
    LatLng originPosition,
    LatLng destinationPosition,
  ) async {
    String urlOriginToDestinationDirectionDetails =
        "https://maps.googleapis.com/maps/api/directions/json?origin=${originPosition.latitude},${originPosition.longitude}&destination=${destinationPosition.latitude},${destinationPosition.longitude}&key=$mapKey";
    var responseDirectionApi = await RequestAssistant.receiveRequest(
      urlOriginToDestinationDirectionDetails,
    );

    // if (responseDirectionApi == "Error Occured. Failed. No Response.") {
    //     return null;
    //   }

    DirectionDetailsInfo directionDetailsInfo = DirectionDetailsInfo();
    directionDetailsInfo.e_points =
        responseDirectionApi["routes"][0]["overview_polyline"]["points"];

    directionDetailsInfo.distance_text =
        responseDirectionApi["routes"][0]["legs"][0]["distance"]["text"];
    directionDetailsInfo.distance_value =
        responseDirectionApi["routes"][0]["legs"][0]["distance"]["value"];

    directionDetailsInfo.duration_text =
        responseDirectionApi["routes"][0]["legs"][0]["duration"]["text"];
    directionDetailsInfo.duration_value =
        responseDirectionApi["routes"][0]["legs"][0]["duration"]["value"];

    return directionDetailsInfo;
  }

  static double calculateFareAmountFromOriginToDestination(
    DirectionDetailsInfo details,
  ) {
    if (details.duration_value == null || details.distance_value == null) {
      return 0;
    }

    double distanceKM = details.distance_value! / 1000;
    double durationMinutes = details.duration_value! / 60;

    // Your target pricing
    double baseFare = 20;
    double perKm = 3;
    double perMinute = 0.5;

    double totalFare =
        baseFare + (distanceKM * perKm) + (durationMinutes * perMinute);

    return double.parse(totalFare.toStringAsFixed(2));
  }

  static sendNotificationToDriverNow(
    String deviceRegistrationToken,
    String userRideRequestId,
    context,
  ) async {
    String destinationAddress = userDropOffAddress;
  String cloudFunctionUrl = "https://sendnotificationtodrivernow-arhypsr5lq-uc.a.run.app";

 Map body = {
  "deviceToken": deviceRegistrationToken,
  "rideRequestId": userRideRequestId,
  "destinationAddress": destinationAddress,
};

  try {
    var response = await http.post(
      Uri.parse(cloudFunctionUrl),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );

    if (response.statusCode == 200) {
      print("Notification sent successfully!");
    } else {
      print("Failed to send notification: ${response.body}");
    }
  } catch (e) {
    print("Error calling Cloud Function: $e");
  }
}

  }

