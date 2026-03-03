import 'package:firebase_auth/firebase_auth.dart';
import 'package:towgo_app/models/direction_details_info.dart';
import 'package:towgo_app/models/user_model.dart';

final FirebaseAuth firebaseAuth = FirebaseAuth.instance;
User? currentUser;

UserModel? userModelCurrentInfo;


List driversList = [];
DirectionDetailsInfo? tripDirectionDetailsInfo;
String userDropOffAddress = "";
String driverCarDetails = "";
String driverName = "";
String driverPhone = "";

double countRatingStar = 0.0;
String titleStarsRating = "";
