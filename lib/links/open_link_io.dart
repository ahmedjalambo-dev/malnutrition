// Android: asks the system to open the link (MainActivity.kt,
// channel "malnutrition/links"). No extra library, no internet permission.
import 'package:flutter/services.dart';

const _channel = MethodChannel('malnutrition/links');

Future<bool> openLinkOnPlatform(Uri url) async =>
    await _channel.invokeMethod<bool>('open', {'url': url.toString()}) ?? false;
