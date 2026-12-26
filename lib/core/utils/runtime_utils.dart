import 'package:flutter/widgets.dart';

/// True when running under Flutter's automated test binding (`TestWidgetsFlutterBinding`
/// or `AutomatedTestWidgetsFlutterBinding`).
bool get isFlutterTestEnvironment =>
    WidgetsBinding.instance.runtimeType.toString().toLowerCase().contains('test');
