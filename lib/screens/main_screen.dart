import 'dart:async';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_geofire/flutter_geofire.dart';
import 'package:flutter_polyline_points/flutter_polyline_points.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:geolocator/geolocator.dart';
import 'package:location/location.dart' as loc;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:towgo_app/Assistants/assistant_methods.dart';
import 'package:towgo_app/Assistants/geofire_assistant.dart';
import 'package:towgo_app/global/global.dart';
import 'package:towgo_app/infoHandler/app_info.dart';
import 'package:towgo_app/models/active_nearby_available_drivers.dart';
import 'package:towgo_app/models/directions.dart';
import 'package:towgo_app/screens/drawer_screen.dart';
import 'package:towgo_app/screens/precise_pickup_location.dart';
import 'package:towgo_app/screens/search_places_screen.dart';
import 'package:towgo_app/splashscreen/splash_screen.dart';
import 'package:towgo_app/widgets/pay_fare_amount_dialog.dart';
import 'package:towgo_app/widgets/progress_dialog.dart';
import 'package:towgo_app/global/maps_key.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  LatLng? pickLocation;
  loc.Location location = loc.Location();
  String? _address;

  final Completer<GoogleMapController> _controllerGoogleMap = Completer();
  GoogleMapController? newGoogleMapController;

  static const CameraPosition _kGooglePlex = CameraPosition(
    target: LatLng(5.6037, -0.1870),
    zoom: 14,
  );

  GlobalKey<ScaffoldState> _scaffoldState = GlobalKey<ScaffoldState>();

  double searchLocationContainerHeight = 220;
  double waitingResponsefromDriverContainerHeight = 0;
  double assignedDriverInfoContainerHeight = 0;
  double suggestedRidesContainerHeight = 0;
  double searchingForDriverContainerHeight = 0;

  Position? userCurrentPosition;
  var geoLocation = Geolocator();

  LocationPermission? _locationPermission;
  double bottomPaddingOfMap = 0;

  List<LatLng> pLineCoOrdinatesList = [];
  Set<Polyline> polylineSet = {};

  Set<Marker> markersSet = {};
  Set<Circle> circlesSet = {};

  String userName = "";
  String userEmail = "";

  bool openNavigationDrawer = true;

  bool activeNearbyDriverKeysLoaded = false;

  BitmapDescriptor? activeNearbyIcon;

  DatabaseReference? referenceRideRequest;

  String selectedVehicleType = "";

  String driverRideStatus = "Driver is coming";
  StreamSubscription<DatabaseEvent>? tripRidesRequestInfoStreamSubscription;

  List<ActiveNearByAvailableDrivers> onlineNearByAvailableDriversList = [];

  String userRideRequestStatus = "";
  bool requestPositionInfo = true;

  Future<void> locateUserPosition() async {
    Position cPosition = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );
    userCurrentPosition = cPosition;

    LatLng latLngPosition = LatLng(
      userCurrentPosition!.latitude,
      userCurrentPosition!.longitude,
    );
    CameraPosition cameraPosition = CameraPosition(
      target: latLngPosition,
      zoom: 15,
    );

    newGoogleMapController!.animateCamera(
      CameraUpdate.newCameraPosition(cameraPosition),
    );

    String humanReadableAddress = await AssistantMethods.reverseGeocodePosition(
      userCurrentPosition!,
      context,
    );

    print("This is or address = " + humanReadableAddress);

    userName = userModelCurrentInfo!.name!;
    userEmail = userModelCurrentInfo!.email!;

    initializeGeoFireListener();

    // AssistantMethods.readTripsKeysForOnlineUser(context);
  }

  initializeGeoFireListener() {
    Geofire.initialize("activeDrivers");

    Geofire.queryAtLocation(
      userCurrentPosition!.latitude,
      userCurrentPosition!.longitude,
      10,
    )!.listen((map) {
      print(map);

      if (map != null) {
        var callBack = map["callBack"];

        switch (callBack) {
          // whenever any driver become active/online
          case Geofire.onKeyEntered:
            ActiveNearByAvailableDrivers activeNearByAvailableDrivers =
                ActiveNearByAvailableDrivers();
            activeNearByAvailableDrivers.locationLatitude = map["latitude"];
            activeNearByAvailableDrivers.locationLongitude = map["longitude"];
            activeNearByAvailableDrivers.driverId = map["key"];
            GeofireAssistant.activeNearByAvailableDriversList.add(
              activeNearByAvailableDrivers,
            );
            if (activeNearbyDriverKeysLoaded == true) {
              displayActiveDriversOnUsersMap();
            }
            break;
          //whenever any driver become non-active/online
          case Geofire.onKeyExited:
            GeofireAssistant.deleteOfflineDriverFromList(map["key"]);
            displayActiveDriversOnUsersMap();
            break;
          //whenever driver moves - update driver location
          case Geofire.onKeyMoved:
            ActiveNearByAvailableDrivers activeNearByAvailableDrivers =
                ActiveNearByAvailableDrivers();
            activeNearByAvailableDrivers.locationLatitude = map["latitude"];
            activeNearByAvailableDrivers.locationLongitude = map["longitude"];
            activeNearByAvailableDrivers.driverId = map["key"];
            GeofireAssistant.updateActiveNearByAvailableDriversLocation(
              activeNearByAvailableDrivers,
            );
            displayActiveDriversOnUsersMap();
            break;

          //display those online active drivers on user's map
          case Geofire.onGeoQueryReady:
            activeNearbyDriverKeysLoaded = true;
            displayActiveDriversOnUsersMap();
            break;
        }
      }

      setState(() {});
    });
  }

  displayActiveDriversOnUsersMap() {
    setState(() {
      markersSet.clear();
      circlesSet.clear();

      Set<Marker> driversMarkerSet = Set<Marker>();

      for (ActiveNearByAvailableDrivers eachDriver
          in GeofireAssistant.activeNearByAvailableDriversList) {
        LatLng eachDriverActivePosition = LatLng(
          eachDriver.locationLatitude!,
          eachDriver.locationLongitude!,
        );

        Marker marker = Marker(
          markerId: MarkerId(eachDriver.driverId!),
          position: eachDriverActivePosition,
          icon: activeNearbyIcon!,
          rotation: 360,
        );

        driversMarkerSet.add(marker);
      }

      setState(() {
        markersSet = driversMarkerSet;
      });
    });
  }

  Future<void> createActiveNearByDriverIconMarker() async {
    activeNearbyIcon ??= await BitmapDescriptor.asset(
      const ImageConfiguration(size: Size(48, 48)),
      "images/Mycar.png",
    );
  }

  Future<void> drawPolylineFromOriginToDestination(bool darkTheme) async {
    var originPosition = Provider.of<AppInfo>(
      context,
      listen: false,
    ).userPickUpLocation;
    var destinationPosition = Provider.of<AppInfo>(
      context,
      listen: false,
    ).userDropOffLocation;

    var originLatLng = LatLng(
      originPosition!.locationLatitude!,
      originPosition.locationLongitude!,
    );
    var destinationLatLng = LatLng(
      destinationPosition!.locationLatitude!,
      destinationPosition.locationLongitude!,
    );

    showDialog(
      context: context,
      builder: (BuildContext context) =>
          ProgressDialog(message: "Please wait..."),
    );

    var directionDetailsInfo =
        await AssistantMethods.obtainOriginToDestinationDirectionDetails(
          originLatLng,
          destinationLatLng,
        );
    setState(() {
      tripDirectionDetailsInfo = directionDetailsInfo;
    });

    Navigator.pop(context);

    PolylinePoints pPoints = PolylinePoints(apiKey: mapKey);
    List<PointLatLng> decodePolyLinePointsResultList =
        PolylinePoints.decodePolyline(directionDetailsInfo.e_points!);

    pLineCoOrdinatesList.clear();

    if (decodePolyLinePointsResultList.isNotEmpty) {
      decodePolyLinePointsResultList.forEach((PointLatLng pointLatLng) {
        pLineCoOrdinatesList.add(
          LatLng(pointLatLng.latitude, pointLatLng.longitude),
        );
      });
    }

    polylineSet.clear();

    setState(() {
      Polyline polyline = Polyline(
        color: darkTheme ? Colors.amberAccent : Colors.blue,
        polylineId: PolylineId("PolylineID"),
        jointType: JointType.round,
        points: pLineCoOrdinatesList,
        startCap: Cap.roundCap,
        endCap: Cap.roundCap,
        geodesic: true,
        width: 5,
      );

      polylineSet.add(polyline);
    });

    LatLngBounds boundsLatLng;
    if (originLatLng.latitude > destinationLatLng.latitude &&
        originLatLng.longitude > destinationLatLng.longitude) {
      boundsLatLng = LatLngBounds(
        southwest: destinationLatLng,
        northeast: originLatLng,
      );
    } else if (originLatLng.longitude > destinationLatLng.longitude) {
      boundsLatLng = LatLngBounds(
        southwest: LatLng(originLatLng.latitude, destinationLatLng.longitude),
        northeast: LatLng(destinationLatLng.latitude, originLatLng.longitude),
      );
    } else if (originLatLng.latitude > destinationLatLng.latitude) {
      boundsLatLng = LatLngBounds(
        southwest: LatLng(destinationLatLng.latitude, originLatLng.longitude),
        northeast: LatLng(originLatLng.latitude, destinationLatLng.longitude),
      );
    } else {
      boundsLatLng = LatLngBounds(
        southwest: originLatLng,
        northeast: destinationLatLng,
      );
    }

    newGoogleMapController!.animateCamera(
      CameraUpdate.newLatLngBounds(boundsLatLng, 65),
    );

    Marker originMarker = Marker(
      markerId: MarkerId("originID"),
      infoWindow: InfoWindow(
        title: originPosition.locationName,
        snippet: "origin",
      ),
      position: originLatLng,
      icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
    );

    Marker destinationMarker = Marker(
      markerId: MarkerId("destinationID"),
      infoWindow: InfoWindow(
        title: destinationPosition.locationName,
        snippet: "Destination",
      ),
      position: destinationLatLng,
      icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
    );

    setState(() {
      markersSet.add(originMarker);
      markersSet.add(destinationMarker);
    });

    Circle originCircle = Circle(
      circleId: CircleId("originID"),
      fillColor: Colors.green,
      radius: 12,
      strokeColor: Colors.white,
      center: originLatLng,
    );

    Circle destinationCircle = Circle(
      circleId: CircleId("destinationID"),
      fillColor: Colors.red,
      radius: 12,
      strokeColor: Colors.white,
      center: destinationLatLng,
    );

    setState(() {
      circlesSet.add(originCircle);
      circlesSet.add(destinationCircle);
    });
  }

  void showSearchingForDriversContainer() {
    setState(() {
      searchingForDriverContainerHeight= 200;
    });
  }

  void showSuggestedRidesContainer() {
    setState(() {
      suggestedRidesContainerHeight = 400;
      bottomPaddingOfMap = 400;
    });
  }

  // getAddressFromLatLng() async {
  //   if (pickLocation == null) return;

  //   Position position = Position(
  //     latitude: pickLocation!.latitude,
  //     longitude: pickLocation!.longitude,
  //     timestamp: DateTime.now(),
  //     accuracy: 1,
  //     altitude: 0,
  //     altitudeAccuracy: 0,
  //     heading: 0,
  //     headingAccuracy: 0,
  //     speed: 0,
  //     speedAccuracy: 0,
  //   );

  //   await AssistantMethods.reverseGeocodePosition(position, context);
  // }

  checkIfLocationPermissionAllowed() async {
    _locationPermission = await Geolocator.requestPermission();
    if (_locationPermission == LocationPermission.denied) {
      _locationPermission = await Geolocator.requestPermission();
    }
  }

  saveRideRequestInformation(String selectedVehicleType) {
    //1. save the rideRequest Information
    referenceRideRequest = FirebaseDatabase.instance
        .ref()
        .child("All Ride Requests")
        .push();

    var originLocation = Provider.of<AppInfo>(
      context,
      listen: false,
    ).userPickUpLocation;
    var destinationLocation = Provider.of<AppInfo>(
      context,
      listen: false,
    ).userDropOffLocation;

    Map originLocationMap = {
      //"key: value"
      "latitude": originLocation!.locationLatitude.toString(),
      "longitude": originLocation.locationLongitude.toString(),
    };

    Map destinationLocationMap = {
      //"key: value"
      "latitude": destinationLocation!.locationLatitude.toString(),
      "longitude": destinationLocation.locationLongitude.toString(),
    };

    Map userInformationMap = {
      "origin": originLocationMap,
      "destination": destinationLocationMap,
      "time": DateTime.now().toString(),
      "userName": userModelCurrentInfo!.name,
      "userPhone": userModelCurrentInfo!.phone,
      "originAddress": originLocation.locationName,
      "destinationAddress": destinationLocation.locationName,
      "driverId": "waiting",
    };

    referenceRideRequest!.set(userInformationMap);

    tripRidesRequestInfoStreamSubscription = referenceRideRequest!.onValue
        .listen((eventSnap) async {
          if (eventSnap.snapshot.value == null) {
            return;
          }
          if ((eventSnap.snapshot.value as Map)["car_details"] != null) {
            setState(() {
              driverCarDetails =
                  (eventSnap.snapshot.value as Map)["car_details"].toString();
            });
          }

          if ((eventSnap.snapshot.value as Map)["driverPhone"] != null) {
            setState(() {
              driverCarDetails =
                  (eventSnap.snapshot.value as Map)["driverPhone"].toString();
            });
          }

          if ((eventSnap.snapshot.value as Map)["driverName"] != null) {
            setState(() {
              driverCarDetails = (eventSnap.snapshot.value as Map)["driverName"]
                  .toString();
            });
          }

          if ((eventSnap.snapshot.value as Map)["status"] != null) {
            setState(() {
              userRideRequestStatus =
                  (eventSnap.snapshot.value as Map)["status"].toString();
            });
          }

          if ((eventSnap.snapshot.value as Map)["driverLocation"] != null) {
            double driverCurrentPositionLat = double.parse(
              (eventSnap.snapshot.value as Map)["driverLocation"]["latitude"]
                  .toString(),
            );
            double driverCurrentPositionLng = double.parse(
              (eventSnap.snapshot.value as Map)["driverLocation"]["longitude"]
                  .toString(),
            );

            LatLng driverCurrentPositionLatLng = LatLng(
              driverCurrentPositionLat,
              driverCurrentPositionLng,
            );

            //status = accepted
            if (userRideRequestStatus == "accepted") {
              updateArrivalTimeToUserPickUpLocation(
                driverCurrentPositionLatLng,
              );
            }
            //status = arrived
            if (userRideRequestStatus == "arrived") {
              setState(() {
                driverRideStatus = "Driver has arrived";
              });
            }

            //status = onTrip
            if (userRideRequestStatus == "ontrip") {
              updateReachingTimeToUserDropOffLocation(
                driverCurrentPositionLatLng,
              );
            }

            if (userRideRequestStatus == "ended") {
              if ((eventSnap.snapshot.value as Map)["fareAmount"] != null) {
                double fareAmount = double.parse((eventSnap.snapshot.value as Map)["fareAmount"].toString());
              
               var response = await showDialog(
                context: context,
                 builder: (BuildContext context) => PayFareAmountDialog(
                  fareAmount: fareAmount,
                 )
                 );

                 if(response == "Cash Paid"){
                  //user can rate the driver now
                  if((eventSnap.snapshot.value as Map)["driverId"] != null){
                    String assignedDriverId = (eventSnap.snapshot.value as Map)["driverId"].toString();
                    // Navigator.push(context, MaterialPageRoute(builder: (c) => RateDriverScreen()));

                    referenceRideRequest!.onDisconnect();
                    tripRidesRequestInfoStreamSubscription!.cancel();
                  }
                 }
              }
            }
          }

        });

        onlineNearByAvailableDriversList = GeofireAssistant.activeNearByAvailableDriversList;
        searchNearestOnlineDrivers(selectedVehicleType);
  }

  searchNearestOnlineDrivers(String selectedVehicleType) async {
    if(onlineNearByAvailableDriversList.length == 0) {
      //cancel/delete the rideRequest Information
      referenceRideRequest!.remove();

      setState(() {
        polylineSet.clear();
        markersSet.clear();
        circlesSet.clear();
        pLineCoOrdinatesList.clear();
      });

      Fluttertoast.showToast(msg: "No online nearest Driver Available");
      Fluttertoast.showToast(msg: "Search Again. \n Restarting App");

      Future.delayed(Duration(milliseconds: 4000), () {
        referenceRideRequest!.remove();
        Navigator.push(context, MaterialPageRoute(builder: (c) => SplashScreen()));
      });
      
      return;
    }

    await retriveOnlineDriverInformation(onlineNearByAvailableDriversList);

    print("Driver List: " + driversList.toString());

   for (var driver in driversList) {

    if (driver == null) continue;

    var carDetails = driver["car_details"];

    if (carDetails == null) continue;

    if (carDetails["type"] == selectedVehicleType &&
      driver["token"] != null) {

    await AssistantMethods.sendNotificationToDriverNow(
      driver["token"],
      referenceRideRequest!.key!,
      context,
    );
  }
}
    
    Fluttertoast.showToast(msg: "Notification sent Successfully");

    showSearchingForDriversContainer();

    await FirebaseDatabase.instance.ref().child("All Ride Requests").child(referenceRideRequest!.key!).child("driverId").onValue.listen((eventRideRequestSnapshot) { 
      print("EventSnapshot: ${eventRideRequestSnapshot.snapshot.value}");
      if(eventRideRequestSnapshot.snapshot.value != null){
        if(eventRideRequestSnapshot.snapshot.value != "waiting"){
          showUiForAssignedDriverInfo();
        }
      }
    });
  }

  Future<void> updateArrivalTimeToUserPickUpLocation(driverCurrentPositionLatLng) async {
    if(requestPositionInfo == true){
      requestPositionInfo = false;
      LatLng userPickUpPosition = LatLng(userCurrentPosition!.latitude, userCurrentPosition!.longitude);

      var directionDetailsInfo = await AssistantMethods.obtainOriginToDestinationDirectionDetails(
        driverCurrentPositionLatLng, userPickUpPosition,
        );

        if(directionDetailsInfo == null){
          return;
        }
        setState(() {
          driverRideStatus = "Driver is coming:" + directionDetailsInfo.duration_text.toString();
        });

        requestPositionInfo = true;
    }
  }

  Future<void> updateReachingTimeToUserDropOffLocation(driverCurrentPositionLatLng) async {
    if(requestPositionInfo == true){
      requestPositionInfo = false;

      var dropOffLocation = Provider.of<AppInfo>(context, listen: false).userDropOffLocation;

      LatLng userDestinationPosition = LatLng(
        dropOffLocation!.locationLatitude!,
        dropOffLocation.locationLongitude!,
        );

        var directionDetailsInfo = await AssistantMethods.obtainOriginToDestinationDirectionDetails(
          driverCurrentPositionLatLng,
          userDestinationPosition
        );

        if(directionDetailsInfo == null){
          return;
        }
        setState(() {
          driverRideStatus = "Going Towards destination: " + directionDetailsInfo.duration_text.toString();
        });

        requestPositionInfo = true;
    }
  }

    void showUiForAssignedDriverInfo() {
      setState(() {
        waitingResponsefromDriverContainerHeight = 0;
        searchLocationContainerHeight = 0;
        assignedDriverInfoContainerHeight = 200;
        suggestedRidesContainerHeight = 0;
        bottomPaddingOfMap = 200;
      });
    }

  Future<void> retriveOnlineDriverInformation(List onlineNearestDriversList) async {

  driversList.clear();

  DatabaseReference ref =
      FirebaseDatabase.instance.ref().child("drivers");

  for (int i = 0; i < onlineNearestDriversList.length; i++) {

    var driverId =
        onlineNearestDriversList[i].driverId.toString();

    DataSnapshot dataSnapshot =
        (await ref.child(driverId).once()).snapshot;

    var driverKeyInfo = dataSnapshot.value;

    // ✅ Only add valid drivers
    if (driverKeyInfo != null &&
        driverKeyInfo is Map &&
        driverKeyInfo["car_details"] != null &&
        driverKeyInfo["token"] != null) {

      driversList.add(driverKeyInfo);

      print("Valid driver added = $driverKeyInfo");
    }
  }
}
  

  @override
  void initState() {
    // TODO: implement initState
    super.initState();

    checkIfLocationPermissionAllowed();
  }

  @override
  Widget build(BuildContext context) {
    bool darkTheme =
        MediaQuery.of(context).platformBrightness == Brightness.dark;
    createActiveNearByDriverIconMarker();

    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus();
      },
      child: Scaffold(
        key: _scaffoldState,
        drawer: DrawerScreen(),
        body: Stack(
          children: [
            GoogleMap(
              padding: EdgeInsets.only(top: 30, bottom: bottomPaddingOfMap),
              mapType: MapType.normal,
              myLocationEnabled: true,
              zoomGesturesEnabled: true,
              zoomControlsEnabled: true,
              initialCameraPosition: _kGooglePlex,
              polylines: polylineSet,
              markers: markersSet,
              circles: circlesSet,
              onMapCreated: (GoogleMapController controller) {
                _controllerGoogleMap.complete(controller);
                newGoogleMapController = controller;

                setState(() {
                  bottomPaddingOfMap = 200;
                });

                locateUserPosition();
              },
              // onCameraMove: (CameraPosition? position) {
              //   if (pickLocation != position!.target) {
              //     setState(() {
              //       pickLocation = position.target;
              //     });
              //   }
              // },
              // onCameraIdle: () async {
              //   if (pickLocation != null) {
              //     await getAddressFromLatLng();
              //   }
              // },
            ),
            // Align(
            //   alignment: Alignment.center,
            //   child: Padding(
            //     padding: EdgeInsets.only(bottom: bottomPaddingOfMap),
            //     child: Image.asset("images/pick.png", height: 45, width: 45),
            //   ),
            // ),

            // custom hamburger button for drawer
            Positioned(
              top: 50,
              left: 20,
              child: Container(
                child: GestureDetector(
                  onTap: () {
                    _scaffoldState.currentState!.openDrawer();
                  },
                  child: CircleAvatar(
                    backgroundColor: darkTheme
                        ? Colors.amber.shade400
                        : Colors.white,
                    child: Icon(
                      Icons.menu,
                      color: darkTheme ? Colors.black : Colors.lightBlue,
                    ),
                  ),
                ),
              ),
            ),

            // ui for  searching location
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Padding(
                padding: EdgeInsets.fromLTRB(10, 50, 10, 10),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: darkTheme ? Colors.black : Colors.white,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              color: darkTheme
                                  ? Colors.grey.shade900
                                  : Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              children: [
                                Container(
                                  decoration: BoxDecoration(
                                    color: darkTheme
                                        ? Colors.grey.shade900
                                        : Colors.grey.shade100,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Column(
                                    children: [
                                      Padding(
                                        padding: EdgeInsets.all(5),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.location_on_outlined,
                                              color: darkTheme
                                                  ? Colors.amber.shade400
                                                  : Colors.blue,
                                            ),
                                            SizedBox(width: 10),
                                            Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  "From",
                                                  style: TextStyle(
                                                    color: darkTheme
                                                        ? Colors.amber.shade400
                                                        : Colors.blue,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                                Text(
                                                  Provider.of<AppInfo>(
                                                            context,
                                                          ).userPickUpLocation !=
                                                          null
                                                      ? (Provider.of<AppInfo>(
                                                                      context,
                                                                    )
                                                                    .userPickUpLocation!
                                                                    .locationName!)
                                                                .substring(
                                                                  0,
                                                                  24,
                                                                ) +
                                                            "..."
                                                      : "Not Getting Address",
                                                  style: TextStyle(
                                                    color: Colors.grey,
                                                    fontSize: 14,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),

                                      SizedBox(height: 5),

                                      Divider(
                                        height: 1,
                                        thickness: 2,
                                        color: darkTheme
                                            ? Colors.amber.shade400
                                            : Colors.blue,
                                      ),

                                      SizedBox(height: 5),

                                      Padding(
                                        padding: EdgeInsets.all(5),
                                        child: GestureDetector(
                                          onTap: () async {
                                            // got to search places screen
                                            var responseFromeSearchScreen =
                                                await Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder: (c) =>
                                                        SearchPlacesScreen(),
                                                  ),
                                                );

                                            if (responseFromeSearchScreen ==
                                                "obtainedDropOff") {
                                              setState(() {
                                                openNavigationDrawer = false;
                                              });
                                            }
                                            await drawPolylineFromOriginToDestination(
                                              darkTheme,
                                            );
                                          },
                                          child: Row(
                                            children: [
                                              Icon(
                                                Icons.location_on_outlined,
                                                color: darkTheme
                                                    ? Colors.amber.shade400
                                                    : Colors.blue,
                                              ),
                                              SizedBox(width: 10),
                                              Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    "To",
                                                    style: TextStyle(
                                                      color: darkTheme
                                                          ? Colors
                                                                .amber
                                                                .shade400
                                                          : Colors.blue,
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                  Text(
                                                    Provider.of<AppInfo>(
                                                              context,
                                                            ).userDropOffLocation !=
                                                            null
                                                        ? Provider.of<AppInfo>(
                                                                context,
                                                              )
                                                              .userDropOffLocation!
                                                              .locationName!
                                                        : "Where to?",
                                                    style: TextStyle(
                                                      color: Colors.grey,
                                                      fontSize: 14,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                          SizedBox(height: 5),

                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (c) => PrecisePickUpScreen(),
                                      ),
                                    );
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: darkTheme
                                        ? Colors.amber.shade400
                                        : Colors.blue,
                                    foregroundColor: darkTheme
                                        ? Colors.black
                                        : Colors.white,
                                    textStyle: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                  child: const Text("Change PickUp Address"),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: () {
                                    if (Provider.of<AppInfo>(
                                          context,
                                          listen: false,
                                        ).userDropOffLocation !=
                                        null) {
                                      showSuggestedRidesContainer();
                                    } else {
                                      Fluttertoast.showToast(
                                        msg:
                                            "Please select destination location",
                                      );
                                    }
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: darkTheme
                                        ? Colors.amber.shade400
                                        : Colors.blue,
                                    foregroundColor: darkTheme
                                        ? Colors.black
                                        : Colors.white,
                                    textStyle: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                  child: const Text("Show Fare"),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            //ui for suggested rides
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                height: suggestedRidesContainerHeight,
                decoration: BoxDecoration(
                  color: darkTheme ? Colors.black : Colors.white,
                  borderRadius: BorderRadius.only(
                    topRight: Radius.circular(20),
                    topLeft: Radius.circular(20),
                  ),
                ),
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: darkTheme
                                  ? Colors.amber.shade400
                                  : Colors.blue,
                              borderRadius: BorderRadius.circular(2),
                            ),
                            child: Icon(Icons.star, color: Colors.white),
                          ),

                          SizedBox(width: 15),

                          Text(
                            Provider.of<AppInfo>(context).userPickUpLocation !=
                                    null
                                ? (Provider.of<AppInfo>(
                                            context,
                                          ).userPickUpLocation!.locationName!)
                                          .substring(0, 24) +
                                      "..."
                                : "Not Getting Address",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                        ],
                      ),

                      SizedBox(height: 20),

                      Row(
                        children: [
                          Container(
                            padding: EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: Colors.grey,
                              borderRadius: BorderRadius.circular(2),
                            ),
                            child: Icon(Icons.star, color: Colors.white),
                          ),

                          SizedBox(width: 15),

                          Text(
                            Provider.of<AppInfo>(context).userDropOffLocation !=
                                    null
                                ? Provider.of<AppInfo>(
                                    context,
                                  ).userDropOffLocation!.locationName!
                                : "Where to?",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                        ],
                      ),

                      SizedBox(height: 20),

                      Text(
                        "SUGGESTED RIDES",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),

                      SizedBox(height: 20),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          GestureDetector(
                            onTap: () {
                              setState(() {
                                selectedVehicleType = "Truck";
                              });
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                color: selectedVehicleType == "Truck"
                                    ? (darkTheme
                                          ? Colors.amber.shade400
                                          : Colors.blue)
                                    : (darkTheme
                                          ? Colors.black54
                                          : Colors.grey[100]),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Padding(
                                padding: EdgeInsets.all(25.0),
                                child: Column(
                                  children: [
                                    Image.asset("images/Truck.png"),

                                    SizedBox(height: 8),

                                    Text(
                                      "Truck",
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: selectedVehicleType == "Truck"
                                            ? (darkTheme
                                                  ? Colors.black
                                                  : Colors.white)
                                            : (darkTheme
                                                  ? Colors.white
                                                  : Colors.black),
                                      ),
                                    ),

                                    SizedBox(height: 2),

                                    Text(
                                      tripDirectionDetailsInfo != null
                                          ? "GH₵ ${AssistantMethods.calculateFareAmountFromOriginToDestination(tripDirectionDetailsInfo!).toStringAsFixed(2)}"
                                          : "Calculating...",
                                      style: TextStyle(
                                        fontSize: 18,
                                        color: Colors.grey,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          GestureDetector(
                            onTap: () {
                              setState(() {
                                selectedVehicleType = "Car";
                              });
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                color: selectedVehicleType == "Car"
                                    ? (darkTheme
                                          ? Colors.amber.shade400
                                          : Colors.blue)
                                    : (darkTheme
                                          ? Colors.black54
                                          : Colors.grey[100]),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Padding(
                                padding: EdgeInsets.all(25.0),
                                child: Column(
                                  children: [
                                    Image.asset("images/Car.png"),

                                    SizedBox(height: 8),

                                    Text(
                                      "Car",
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: selectedVehicleType == "Car"
                                            ? (darkTheme
                                                  ? Colors.black
                                                  : Colors.white)
                                            : (darkTheme
                                                  ? Colors.white
                                                  : Colors.black),
                                      ),
                                    ),

                                    SizedBox(height: 2),

                                    Text(
                                      tripDirectionDetailsInfo != null
                                          ? "GH₵ ${AssistantMethods.calculateFareAmountFromOriginToDestination(tripDirectionDetailsInfo!).toStringAsFixed(2)}"
                                          : "Calculating...",
                                      style: TextStyle(
                                        fontSize: 18,
                                        color: Colors.grey,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      SizedBox(height: 20),

                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            if (selectedVehicleType != "") {
                              saveRideRequestInformation(selectedVehicleType);
                            } else {
                              Fluttertoast.showToast(
                                msg:
                                    "Please select a vehicle from \n suggested rides",
                              );
                            }
                          },
                          child: Container(
                            padding: EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: darkTheme
                                  ? Colors.amber.shade400
                                  : Colors.blue,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Center(
                              child: Text(
                                "Request a ride",
                                style: TextStyle(
                                  color: darkTheme
                                      ? Colors.black
                                      : Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 20,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            //Requesting a ride
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                height: searchingForDriverContainerHeight,
                decoration: BoxDecoration(
                  color: darkTheme ? Colors.black : Colors.white,
                  borderRadius: BorderRadius.only(topLeft: Radius.circular(15), topRight: Radius.circular(15)),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24, vertical: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      LinearProgressIndicator(
                        color: darkTheme ? Colors.amber.shade400 : Colors.blue,
                      ),

                      SizedBox(height: 10,),

                      Center(
                        child: Text(
                          "Searching for driver...",
                          style: TextStyle(
                            color: Colors.grey,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      SizedBox(height: 20,),

                      GestureDetector(
                        onTap: () {
                          referenceRideRequest!.remove();
                          setState(() {
                            searchingForDriverContainerHeight = 0;
                            suggestedRidesContainerHeight = 0;
                          });
                        },
                        child: Container(
                          height: 50,
                          width: 50,
                          decoration: BoxDecoration(
                            color: darkTheme ? Colors.black : Colors.white,
                            borderRadius: BorderRadius.circular(25),
                            border: Border.all(width: 1, color: Colors.grey),
                          ),
                          child: Icon(Icons.close, size: 25,),
                        ),
                      ),

                      SizedBox(height: 15,),

                      SizedBox(
                        width: double.infinity,
                        child: Text(
                          "Cancel",
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      )
                    ],
                  ),
                  ),
               ),
              ),

            // Positioned(
            //   top: 40,
            //   right: 20,
            //   left: 20,
            //   child: Container(
            //     decoration: BoxDecoration(
            //       border: Border.all(color: Colors.black),
            //       color: Colors.white,
            //     ),
            //     padding: EdgeInsets.all(20),
            //     child: Text(
            //       Provider.of<AppInfo>(context).userPickUpLocation !=null
            //       ?(Provider.of<AppInfo>(context).userPickUpLocation!.locationName!).substring(0, 24) + "..."
            //       : "Not Getting Address",
            //       overflow: TextOverflow.visible,
            //       softWrap: true,
            //     ),
            //   ),
            // ),
          ],
        ),
      ),
    );
  }
}
