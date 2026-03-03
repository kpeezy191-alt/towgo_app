import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:location/location.dart' as loc;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:towgo_app/Assistants/assistant_methods.dart';
import 'package:towgo_app/infoHandler/app_info.dart';


class PrecisePickUpScreen extends StatefulWidget {
  const PrecisePickUpScreen({super.key});

  @override
  State<PrecisePickUpScreen> createState() => _PrecisePickUpScreenState();
}

class _PrecisePickUpScreenState extends State<PrecisePickUpScreen> {

  LatLng? pickLocation;
  loc.Location location = loc.Location();
  String? _address;

  final Completer<GoogleMapController> _controllerGoogleMap = Completer();
  GoogleMapController? newGoogleMapController;

   Position? userCurrentPosition;
   double bottomPaddingOfMap = 0;

  static const CameraPosition _kGooglePlex = CameraPosition(
    target: LatLng(5.6037, -0.1870),
    zoom: 14,
  );

  GlobalKey<ScaffoldState> _scaffoldState = GlobalKey<ScaffoldState>();

   locateUserPosition() async {Position cPosition = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),);
    userCurrentPosition = cPosition;

    LatLng latLngPosition = LatLng(userCurrentPosition!.latitude,userCurrentPosition!.longitude,);
    CameraPosition cameraPosition = CameraPosition(target: latLngPosition,zoom: 15,);

    newGoogleMapController!.animateCamera(CameraUpdate.newCameraPosition(cameraPosition),);

    String humanReadableAddress = await AssistantMethods.reverseGeocodePosition(userCurrentPosition!,context);

 }

  getAddressFromLatLng() async {
    if (pickLocation == null) return;

    Position position = Position(
      latitude: pickLocation!.latitude,
      longitude: pickLocation!.longitude,
      timestamp: DateTime.now(),
      accuracy: 1,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );

    await AssistantMethods.reverseGeocodePosition(position, context);
  }


  @override
  Widget build(BuildContext context) {

    bool darkTheme =MediaQuery.of(context).platformBrightness == Brightness.dark;

    return Scaffold(
      body: Stack(
        children: [
          GoogleMap(
              padding: EdgeInsets.only(top: 100, bottom:  bottomPaddingOfMap),
              mapType: MapType.normal,
              myLocationEnabled: true,
              zoomGesturesEnabled: true,
              zoomControlsEnabled: true,
              initialCameraPosition: _kGooglePlex,
              onMapCreated: (GoogleMapController controller) {
                _controllerGoogleMap.complete(controller);
                newGoogleMapController = controller;

                setState(() {
                  bottomPaddingOfMap = 50;
                });

                locateUserPosition();
              },
              onCameraMove: (CameraPosition? position) {
                if (pickLocation != position!.target) {
                  setState(() {
                    pickLocation = position.target;
                  });
                }
              },
              onCameraIdle: () async {
                if (pickLocation != null) {
                  await getAddressFromLatLng();
                }
              },
            ),
            Align(
              alignment: Alignment.center,
              child: Padding(
                padding:  EdgeInsets.only(top: 60, bottom: bottomPaddingOfMap),
                child: Image.asset("images/pick.png", height: 45, width: 45),
              ),
            ),

             Positioned(
              top: 40,
              right: 20,
              left: 20,
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.black),
                  color: Colors.white,
                ),
                padding: EdgeInsets.all(20),
                child: Text(
                  Provider.of<AppInfo>(context).userPickUpLocation !=null
                  ?(Provider.of<AppInfo>(context).userPickUpLocation!.locationName!).substring(0, 24) + "..."
                  : "Not Getting Address",
                  overflow: TextOverflow.visible,
                  softWrap: true,
                ),
              ),
            ),

            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Padding(
                padding: EdgeInsets.all(12),
                child: ElevatedButton(
                  onPressed: (){
                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                   backgroundColor: darkTheme 
                  ? Colors.amber.shade400 
                  : Colors.blue,
                  foregroundColor: darkTheme 
                  ? Colors.black 
                  : Colors.white,
                    textStyle: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    )
                  ),
                  child: Text("Set Current Location"),
                ),
              ),
             ),

        ],
      ),
    );
  }
} 