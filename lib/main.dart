import 'dart:async';
import 'dart:convert';
import 'dart:io'
    show Platform, HttpHeaders, HttpClient, HttpClientRequest, HttpClientResponse;
import 'dart:math' as math;
import 'dart:ui';

import 'package:appsflyer_sdk/appsflyer_sdk.dart' as appsflyer_core;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show MethodChannel, SystemChannel, SystemChrome, SystemUiOverlayStyle, MethodCall;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:tripriviera/pushtrip.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz_zone;

import 'apptrip.dart';

// ============================================================================
// Константы (не трогаем строки)
// ============================================================================

const String goldLuxuryLoadedOnceKey = 'loaded_once';
const String goldLuxuryStatEndpoint = 'https://src.tripriviera.team/stat';
const String goldLuxuryCachedFcmKey = 'cached_fcm';
const String goldLuxuryCachedDeepKey = 'cached_deep_push_uri';

// ============================================================================
// Лоадер: пальма цвета тиффани с падающими кружками
// ============================================================================

class TripPalmLoader extends StatefulWidget {
  const TripPalmLoader({Key? key}) : super(key: key);

  @override
  State<TripPalmLoader> createState() => _TripPalmLoaderState();
}

class _TripPalmLoaderState extends State<TripPalmLoader>
    with SingleTickerProviderStateMixin {
  late AnimationController tripPalmController;
  late Animation<double> tripPalmSwingAnimation;
  late Animation<double> tripPalmCircleFallAnimation;

  @override
  void initState() {
    super.initState();

    tripPalmController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();

    tripPalmSwingAnimation = CurvedAnimation(
      parent: tripPalmController,
      curve: Curves.easeInOut,
    );

    tripPalmCircleFallAnimation = CurvedAnimation(
      parent: tripPalmController,
      curve: Curves.linear,
    );
  }

  @override
  void dispose() {
    tripPalmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const Color tripBackground = Color(0xFF05071B);
    const Color tripTiffany = Color(0xFF40E0D0);

    return Container(
      color: tripBackground,
      child: Center(
        child: AnimatedBuilder(
          animation: tripPalmController,
          builder: (BuildContext context, Widget? child) {
            final double swingValue = (math.sin(tripPalmSwingAnimation.value * 2 * math.pi) * 0.15);
            final double fallValue = tripPalmCircleFallAnimation.value;

            return SizedBox(
              width: 220,
              height: 260,
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  // Падающие кружки
                  Positioned(
                    top: 120 + 80 * fallValue,
                    left: 80 + 20 * math.sin(fallValue * 2 * math.pi),
                    child: _TripFallingCircle(
                      radius: 6,
                      color: tripTiffany.withOpacity(0.9),
                    ),
                  ),
                  Positioned(
                    top: 120 + 60 * ((fallValue + 0.3) % 1.0),
                    right: 80 + 10 * math.cos(fallValue * 2 * math.pi),
                    child: _TripFallingCircle(
                      radius: 4,
                      color: tripTiffany.withOpacity(0.7),
                    ),
                  ),
                  Positioned(
                    top: 120 + 70 * ((fallValue + 0.6) % 1.0),
                    left: 110 + 15 * math.sin(fallValue * 2 * math.pi),
                    child: _TripFallingCircle(
                      radius: 5,
                      color: tripTiffany.withOpacity(0.6),
                    ),
                  ),

                  // Пальма
                  Transform.rotate(
                    angle: swingValue,
                    alignment: Alignment.bottomCenter,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        // Крона (листья)
                        Stack(
                          alignment: Alignment.center,
                          children: <Widget>[
                            _TripPalmLeaf(
                              angle: -0.6,
                              color: tripTiffany,
                            ),
                            _TripPalmLeaf(
                              angle: -0.2,
                              color: tripTiffany.withOpacity(0.9),
                            ),
                            _TripPalmLeaf(
                              angle: 0.2,
                              color: tripTiffany.withOpacity(0.85),
                            ),
                            _TripPalmLeaf(
                              angle: 0.6,
                              color: tripTiffany.withOpacity(0.8),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        // Ствол
                        Container(
                          width: 10,
                          height: 80,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: <Color>[
                                tripTiffany.withOpacity(0.9),
                                tripTiffany.withOpacity(0.3),
                              ],
                            ),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: tripTiffany.withOpacity(0.4),
                                blurRadius: 20,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Песок/основание
                        Container(
                          width: 120,
                          height: 8,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(50),
                            color: Colors.white.withOpacity(0.08),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: tripTiffany.withOpacity(0.25),
                                blurRadius: 18,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TripFallingCircle extends StatelessWidget {
  final double radius;
  final Color color;

  const _TripFallingCircle({
    required this.radius,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: color.withOpacity(0.7),
            blurRadius: 10,
            spreadRadius: 1,
          ),
        ],
      ),
    );
  }
}

class _TripPalmLeaf extends StatelessWidget {
  final double angle;
  final Color color;

  const _TripPalmLeaf({
    required this.angle,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: angle,
      child: Container(
        width: 90,
        height: 24,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(40),
          gradient: LinearGradient(
            colors: <Color>[
              color.withOpacity(0.2),
              color,
            ],
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: color.withOpacity(0.4),
              blurRadius: 15,
              spreadRadius: 1,
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// Лёгкие сервисы
// ============================================================================

class TripLoggerService {
  static final TripLoggerService sharedInstance =
  TripLoggerService._internalConstructor();

  TripLoggerService._internalConstructor();

  factory TripLoggerService() => sharedInstance;

  final Connectivity tripConnectivity = Connectivity();

  void tripLogInfo(Object message) => debugPrint('[I] $message');
  void tripLogWarn(Object message) => debugPrint('[W] $message');
  void tripLogError(Object message) => debugPrint('[E] $message');
}

class TripNetworkService {
  final TripLoggerService tripLogger = TripLoggerService();

  Future<bool> tripIsOnline() async {
    final List<ConnectivityResult> tripResults =
    await tripLogger.tripConnectivity.checkConnectivity();
    return tripResults.isNotEmpty &&
        !tripResults.contains(ConnectivityResult.none);
  }

  Future<void> tripPostJson(
      String url,
      Map<String, dynamic> data,
      ) async {
    try {
      await http.post(
        Uri.parse(url),
        headers: <String, String>{'Content-Type': 'application/json'},
        body: jsonEncode(data),
      );
    } catch (error) {
      tripLogger.tripLogError('postJson error: $error');
    }
  }
}

// ============================================================================
// Профиль устройства
// ============================================================================

class TripDeviceProfile {
  String? tripDeviceId;
  String? tripSessionId = 'retrocar-session';
  String? tripPlatformName;
  String? tripOsVersion;
  String? tripAppVersion;
  String? tripLanguageCode;
  String? tripTimezoneName;
  bool tripPushEnabled = false;

  Future<void> tripInitialize() async {
    final DeviceInfoPlugin tripDeviceInfoPlugin = DeviceInfoPlugin();

    if (Platform.isAndroid) {
      final AndroidDeviceInfo tripAndroidInfo =
      await tripDeviceInfoPlugin.androidInfo;
      tripDeviceId = tripAndroidInfo.id;
      tripPlatformName = 'android';
      tripOsVersion = tripAndroidInfo.version.release;
    } else if (Platform.isIOS) {
      final IosDeviceInfo tripIosInfo = await tripDeviceInfoPlugin.iosInfo;
      tripDeviceId = tripIosInfo.identifierForVendor;
      tripPlatformName = 'ios';
      tripOsVersion = tripIosInfo.systemVersion;
    }

    final PackageInfo tripPackageInfo = await PackageInfo.fromPlatform();
    tripAppVersion = tripPackageInfo.version;
    tripLanguageCode = Platform.localeName.split('_').first;
    tripTimezoneName = tz_zone.local.name;
    tripSessionId = 'tripriviera-${DateTime.now().millisecondsSinceEpoch}';
  }

  Map<String, dynamic> tripToMap({String? fcmToken}) => <String, dynamic>{
    'fcm_token': fcmToken ?? 'missing_token',
    'device_id': tripDeviceId ?? 'missing_id',
    'app_name': 'tripriviera',
    'instance_id': tripSessionId ?? 'missing_session',
    'platform': tripPlatformName ?? 'missing_system',
    'os_version': tripOsVersion ?? 'missing_build',
    'app_version': tripAppVersion ?? 'missing_app',
    'language': tripLanguageCode ?? 'en',
    'timezone': tripTimezoneName ?? 'UTC',
    'push_enabled': tripPushEnabled,
  };
}

// ============================================================================
// AppsFlyer Spy
// ============================================================================

class TripAnalyticsSpyService {
  appsflyer_core.AppsFlyerOptions? tripAppsFlyerOptions;
  appsflyer_core.AppsflyerSdk? tripAppsFlyerSdk;

  String tripAppsFlyerUid = '';
  String tripAppsFlyerData = '';

  void tripStartTracking({VoidCallback? onUpdate}) {
    final appsflyer_core.AppsFlyerOptions tripConfig =
    appsflyer_core.AppsFlyerOptions(
      afDevKey: 'qsBLmy7dAXDQhowM8V3ca4',
      appId: '6758392958',
      showDebug: true,
      timeToWaitForATTUserAuthorization: 0,
    );

    tripAppsFlyerOptions = tripConfig;
    tripAppsFlyerSdk = appsflyer_core.AppsflyerSdk(tripConfig);

    tripAppsFlyerSdk?.initSdk(
      registerConversionDataCallback: true,
      registerOnAppOpenAttributionCallback: true,
      registerOnDeepLinkingCallback: true,
    );

    tripAppsFlyerSdk?.startSDK(
      onSuccess: () =>
          TripLoggerService().tripLogInfo('RetroCarAnalyticsSpy started'),
      onError: (int code, String msg) => TripLoggerService()
          .tripLogError('RetroCarAnalyticsSpy error $code: $msg'),
    );

    tripAppsFlyerSdk?.onInstallConversionData((dynamic value) {
      tripAppsFlyerData = value.toString();
      onUpdate?.call();
    });

    tripAppsFlyerSdk?.getAppsFlyerUID().then((dynamic value) {
      tripAppsFlyerUid = value.toString();
      onUpdate?.call();
    });
  }
}

// ============================================================================
// FCM фон
// ============================================================================

@pragma('vm:entry-point')
Future<void> tripFcmBackgroundHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  TripLoggerService().tripLogInfo('bg-fcm: ${message.messageId}');
  TripLoggerService().tripLogInfo('bg-data: ${message.data}');

  final dynamic tripLink = message.data['uri'];
  if (tripLink != null) {
    try {
      final SharedPreferences tripPrefs =
      await SharedPreferences.getInstance();
      await tripPrefs.setString(
        goldLuxuryCachedDeepKey,
        tripLink.toString(),
      );
    } catch (e) {
      TripLoggerService().tripLogError('bg-fcm save deep failed: $e');
    }
  }
}

// ============================================================================
// FCM Bridge
// ============================================================================

class TripFcmBridge {
  final TripLoggerService tripLogger = TripLoggerService();
  String? tripToken;
  final List<void Function(String)> tripTokenWaiters =
  <void Function(String)>[];

  String? get tripFcmToken => tripToken;

  TripFcmBridge() {
    const MethodChannel('com.example.fcm/token')
        .setMethodCallHandler((MethodCall call) async {
      if (call.method == 'setToken') {
        final String tripTokenString = call.arguments as String;
        if (tripTokenString.isNotEmpty) {
          tripSetToken(tripTokenString);
        }
      }
    });

    tripRestoreToken();
  }

  Future<void> tripRestoreToken() async {
    try {
      final SharedPreferences tripPrefs =
      await SharedPreferences.getInstance();
      final String? tripCachedToken =
      tripPrefs.getString(goldLuxuryCachedFcmKey);
      if (tripCachedToken != null && tripCachedToken.isNotEmpty) {
        tripSetToken(tripCachedToken, notify: false);
      }
    } catch (_) {}
  }

  Future<void> tripPersistToken(String newToken) async {
    try {
      final SharedPreferences tripPrefs =
      await SharedPreferences.getInstance();
      await tripPrefs.setString(goldLuxuryCachedFcmKey, newToken);
    } catch (_) {}
  }

  void tripSetToken(
      String newToken, {
        bool notify = true,
      }) {
    tripToken = newToken;
    tripPersistToken(newToken);
    if (notify) {
      for (final void Function(String) tripCallback
      in List<void Function(String)>.from(tripTokenWaiters)) {
        try {
          tripCallback(newToken);
        } catch (error) {
          tripLogger.tripLogWarn('fcm waiter error: $error');
        }
      }
      tripTokenWaiters.clear();
    }
  }

  Future<void> tripWaitForToken(
      Function(String token) tripOnToken,
      ) async {
    try {
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if ((tripToken ?? '').isNotEmpty) {
        tripOnToken(tripToken!);
        return;
      }

      tripTokenWaiters.add(tripOnToken);
    } catch (error) {
      tripLogger.tripLogError('waitToken error: $error');
    }
  }
}

// ============================================================================
// Splash / Hall
// ============================================================================

class TripHall extends StatefulWidget {
  const TripHall({Key? key}) : super(key: key);

  @override
  State<TripHall> createState() => _TripHallState();
}

class _TripHallState extends State<TripHall> {
  final TripFcmBridge tripFcmBridge = TripFcmBridge();
  bool tripNavigatedOnce = false;
  Timer? tripFallbackTimer;

  @override
  void initState() {
    super.initState();

    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.black,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
    ));

    tripFcmBridge.tripWaitForToken((String tripToken) {
      tripGoToHarbor(tripToken);
    });

    tripFallbackTimer = Timer(
      const Duration(seconds: 8),
          () => tripGoToHarbor(''),
    );
  }

  void tripGoToHarbor(String tripSignal) {
    if (tripNavigatedOnce) return;
    tripNavigatedOnce = true;
    tripFallbackTimer?.cancel();

    Navigator.pushReplacement(
      context,
      MaterialPageRoute<Widget>(
        builder: (BuildContext context) =>
            TripHarbor(tripSignal: tripSignal),
      ),
    );
  }

  @override
  void dispose() {
    tripFallbackTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: TripPalmLoader(),
      ),
    );
  }
}

// ============================================================================
// ViewModel + Courier
// ============================================================================

class TripBosunViewModel {
  final TripDeviceProfile tripDeviceProfile;
  final TripAnalyticsSpyService tripAnalyticsSpy;

  TripBosunViewModel({
    required this.tripDeviceProfile,
    required this.tripAnalyticsSpy,
  });

  Map<String, dynamic> tripDeviceMap(String? fcmToken) =>
      tripDeviceProfile.tripToMap(fcmToken: fcmToken);

  Map<String, dynamic> tripAppsFlyerPayload(
      String? token, {
        String? deepLink,
      }) =>
      <String, dynamic>{
        'content': <String, dynamic>{
          'af_data': tripAnalyticsSpy.tripAppsFlyerData,
          'af_id': tripAnalyticsSpy.tripAppsFlyerUid,
          'fb_app_name': 'tripriviera',
          'app_name': 'tripriviera',
          'deep': deepLink,
          'bundle_identifier': 'com.tripviea.vieratrip.tripriviera',
          'app_version': '1.0.0',
          'apple_id': '6758392958',
          'fcm_token': token ?? 'no_token',
          'device_id': tripDeviceProfile.tripDeviceId ?? 'no_device',
          'instance_id': tripDeviceProfile.tripSessionId ?? 'no_instance',
          'platform': tripDeviceProfile.tripPlatformName ?? 'no_type',
          'os_version': tripDeviceProfile.tripOsVersion ?? 'no_os',
          'app_version': tripDeviceProfile.tripAppVersion ?? 'no_app',
          'language': tripDeviceProfile.tripLanguageCode ?? 'en',
          'timezone': tripDeviceProfile.tripTimezoneName ?? 'UTC',
          'push_enabled': tripDeviceProfile.tripPushEnabled,
          'useruid': tripAnalyticsSpy.tripAppsFlyerUid,
        },
      };
}

class TripCourierService {
  final TripBosunViewModel tripBosun;
  final InAppWebViewController? Function() tripGetWebViewController;

  TripCourierService({
    required this.tripBosun,
    required this.tripGetWebViewController,
  });

  Future<void> tripPutDeviceToLocalStorage(String? token) async {
    final InAppWebViewController? controller = tripGetWebViewController();
    if (controller == null) return;

    final Map<String, dynamic> tripMap = tripBosun.tripDeviceMap(token);
    await controller.evaluateJavascript(
      source:
      "localStorage.setItem('app_data', JSON.stringify(${jsonEncode(tripMap)}));",
    );
  }

  Future<void> tripSendRawToPage(
      String? token, {
        String? deepLink,
      }) async {
    final InAppWebViewController? controller = tripGetWebViewController();
    if (controller == null) return;

    final Map<String, dynamic> tripPayload = tripBosun.tripAppsFlyerPayload(
      token,
      deepLink: deepLink,
    );
    final String tripJsonString = jsonEncode(tripPayload);

    TripLoggerService().tripLogInfo('SendRawData: $tripJsonString');

    await controller.evaluateJavascript(
      source: 'sendRawData(${jsonEncode(tripJsonString)});',
    );
  }
}

// ============================================================================
// Переходы/статистика
// ============================================================================

Future<String> tripResolveFinalUrl(
    String startUrl, {
      int maxHops = 10,
    }) async {
  final HttpClient tripHttpClient = HttpClient();

  try {
    Uri tripCurrentUri = Uri.parse(startUrl);

    for (int i = 0; i < maxHops; i++) {
      final HttpClientRequest tripRequest =
      await tripHttpClient.getUrl(tripCurrentUri);
      tripRequest.followRedirects = false;
      final HttpClientResponse tripResponse = await tripRequest.close();

      if (tripResponse.isRedirect) {
        final String? tripLocationHeader =
        tripResponse.headers.value(HttpHeaders.locationHeader);
        if (tripLocationHeader == null || tripLocationHeader.isEmpty) {
          break;
        }

        final Uri tripNextUri = Uri.parse(tripLocationHeader);
        tripCurrentUri = tripNextUri.hasScheme
            ? tripNextUri
            : tripCurrentUri.resolveUri(tripNextUri);
        continue;
      }

      return tripCurrentUri.toString();
    }

    return tripCurrentUri.toString();
  } catch (error) {
    debugPrint('goldenLuxuryResolveFinalUrl error: $error');
    return startUrl;
  } finally {
    tripHttpClient.close(force: true);
  }
}

Future<void> tripPostStat({
  required String event,
  required int timeStart,
  required String url,
  required int timeFinish,
  required String appSid,
  int? firstPageLoadTs,
}) async {
  try {
    final String tripResolvedUrl = await tripResolveFinalUrl(url);

    final Map<String, dynamic> tripPayload = <String, dynamic>{
      'event': event,
      'timestart': timeStart,
      'timefinsh': timeFinish,
      'url': tripResolvedUrl,
      'appleID': '6758392958',
      'open_count': '$appSid/$timeStart',
    };

    debugPrint('goldenLuxuryStat $tripPayload');

    final http.Response tripResponse = await http.post(
      Uri.parse('$goldLuxuryStatEndpoint/$appSid'),
      headers: <String, String>{
        'Content-Type': 'application/json',
      },
      body: jsonEncode(tripPayload),
    );

    debugPrint(
        'goldenLuxuryStat resp=${tripResponse.statusCode} body=${tripResponse.body}');
  } catch (error) {
    debugPrint('goldenLuxuryPostStat error: $error');
  }
}

// ============================================================================
// Главный WebView — Harbor
// ============================================================================

class TripHarbor extends StatefulWidget {
  final String? tripSignal;

  const TripHarbor({super.key, required this.tripSignal});

  @override
  State<TripHarbor> createState() => _TripHarborState();
}

class _TripHarborState extends State<TripHarbor>
    with WidgetsBindingObserver {
  InAppWebViewController? tripWebViewController;
  final String tripHomeUrl = 'https://src.tripriviera.team/';

  int tripWebViewKeyCounter = 0;
  DateTime? tripSleepAt;
  bool tripVeilVisible = false;
  double tripWarmProgress = 0.0;
  late Timer tripWarmTimer;
  final int tripWarmSeconds = 6;
  bool tripCoverVisible = true;

  bool tripLoadedOnceSent = false;
  int? tripFirstPageTimestamp;

  TripCourierService? tripCourier;
  TripBosunViewModel? tripBosunViewModel;

  String tripCurrentUrl = '';
  int tripStartLoadTimestamp = 0;

  final TripDeviceProfile tripDeviceProfile = TripDeviceProfile();
  final TripAnalyticsSpyService tripAnalyticsSpyService =
  TripAnalyticsSpyService();
  bool tripUseSafeArea = false;

  final Set<String> tripSpecialSchemes = <String>{
    'tg',
    'telegram',
    'whatsapp',
    'viber',
    'skype',
    'fb-messenger',
    'sgnl',
    'tel',
    'mailto',
    'bnl',
  };

  final Set<String> tripExternalHosts = <String>{
    't.me',
    'telegram.me',
    'telegram.dog',
    'wa.me',
    'api.whatsapp.com',
    'chat.whatsapp.com',
    'm.me',
    'signal.me',
    'bnl.com',
    'www.bnl.com',
    'facebook.com',
    'www.facebook.com',
    'm.facebook.com',
    'instagram.com',
    'www.instagram.com',
    'twitter.com',
    'www.twitter.com',
    'x.com',
    'www.x.com',
  };

  String? tripDeepLinkFromPush;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    tripFirstPageTimestamp = DateTime.now().millisecondsSinceEpoch;

    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          tripCoverVisible = false;
        });
      }
    });

    Future<void>.delayed(const Duration(seconds: 7), () {
      if (!mounted) return;
      setState(() {
        tripVeilVisible = true;
      });
    });

    tripBootHarbor();
  }

  Future<void> tripLoadLoadedFlag() async {
    final SharedPreferences tripPrefs =
    await SharedPreferences.getInstance();
    tripLoadedOnceSent = tripPrefs.getBool(goldLuxuryLoadedOnceKey) ?? false;
  }

  Future<void> tripSaveLoadedFlag() async {
    final SharedPreferences tripPrefs =
    await SharedPreferences.getInstance();
    await tripPrefs.setBool(goldLuxuryLoadedOnceKey, true);
    tripLoadedOnceSent = true;
  }

  Future<void> tripLoadCachedDeep() async {
    try {
      final SharedPreferences tripPrefs =
      await SharedPreferences.getInstance();
      final String? tripCached =
      tripPrefs.getString(goldLuxuryCachedDeepKey);
      if ((tripCached ?? '').isNotEmpty) {
        tripDeepLinkFromPush = tripCached;
      }
    } catch (_) {}
  }

  Future<void> tripSaveCachedDeep(String uri) async {
    try {
      final SharedPreferences tripPrefs =
      await SharedPreferences.getInstance();
      await tripPrefs.setString(goldLuxuryCachedDeepKey, uri);
    } catch (_) {}
  }

  Future<void> tripSendLoadedOnce({
    required String url,
    required int timestart,
  }) async {
    if (tripLoadedOnceSent) {
      debugPrint('Loaded already sent, skip');
      return;
    }

    final int tripNow = DateTime.now().millisecondsSinceEpoch;

    await tripPostStat(
      event: 'Loaded',
      timeStart: timestart,
      timeFinish: tripNow,
      url: url,
      appSid: tripAnalyticsSpyService.tripAppsFlyerUid,
      firstPageLoadTs: tripFirstPageTimestamp,
    );

    await tripSaveLoadedFlag();
  }

  void tripBootHarbor() {
    tripStartWarmProgress();
    tripWireFcmHandlers();
    tripAnalyticsSpyService.tripStartTracking(
      onUpdate: () => setState(() {}),
    );
    tripBindNotificationTap();
    tripPrepareDeviceProfile();

    Future<void>.delayed(const Duration(seconds: 6), () async {
      await tripPushDeviceInfo();
      await tripPushAppsFlyerData();
    });
  }

  void tripWireFcmHandlers() {
    FirebaseMessaging.onMessage.listen((RemoteMessage tripMessage) async {
      final dynamic tripLink = tripMessage.data['uri'];
      if (tripLink != null) {
        final String tripUri = tripLink.toString();
        tripDeepLinkFromPush = tripUri;
        await tripSaveCachedDeep(tripUri);
        tripNavigateToUri(tripUri);
      } else {
        tripResetHomeAfterDelay();
      }
    });

    FirebaseMessaging.onMessageOpenedApp
        .listen((RemoteMessage tripMessage) async {
      final dynamic tripLink = tripMessage.data['uri'];
      if (tripLink != null) {
        final String tripUri = tripLink.toString();
        tripDeepLinkFromPush = tripUri;
        await tripSaveCachedDeep(tripUri);
        tripNavigateToUri(tripUri);
      } else {
        tripResetHomeAfterDelay();
      }
    });
  }

  void tripBindNotificationTap() {
    MethodChannel('com.example.fcm/notification')
        .setMethodCallHandler((MethodCall call) async {
      if (call.method == 'onNotificationTap') {
        final Map<String, dynamic> tripPayload =
        Map<String, dynamic>.from(call.arguments);
        if (tripPayload['uri'] != null &&
            !tripPayload['uri'].toString().contains('Нет URI')) {
          final String tripUri = tripPayload['uri'].toString();
          tripDeepLinkFromPush = tripUri;
          await tripSaveCachedDeep(tripUri);

          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute<Widget>(
              builder: (BuildContext context) => TripTableView(tripUri),
            ),
                (Route<dynamic> route) => false,
          );
        }
      }
    });
  }

  Future<void> tripPrepareDeviceProfile() async {
    try {
      await tripDeviceProfile.tripInitialize();

      final FirebaseMessaging tripMessaging = FirebaseMessaging.instance;
      final NotificationSettings tripSettings =
      await tripMessaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      tripDeviceProfile.tripPushEnabled =
          tripSettings.authorizationStatus ==
              AuthorizationStatus.authorized ||
              tripSettings.authorizationStatus ==
                  AuthorizationStatus.provisional;

      await tripLoadLoadedFlag();
      await tripLoadCachedDeep();

      tripBosunViewModel = TripBosunViewModel(
        tripDeviceProfile: tripDeviceProfile,
        tripAnalyticsSpy: tripAnalyticsSpyService,
      );

      tripCourier = TripCourierService(
        tripBosun: tripBosunViewModel!,
        tripGetWebViewController: () => tripWebViewController,
      );
    } catch (error) {
      TripLoggerService().tripLogError('prepareDeviceProfile fail: $error');
    }
  }

  void tripNavigateToUri(String link) async {
    try {
      await tripWebViewController?.loadUrl(
        urlRequest: URLRequest(url: WebUri(link)),
      );
    } catch (error) {
      TripLoggerService().tripLogError('navigate error: $error');
    }
  }

  void tripResetHomeAfterDelay() {
    Future<void>.delayed(const Duration(seconds: 3), () {
      try {
        tripWebViewController?.loadUrl(
          urlRequest: URLRequest(url: WebUri(tripHomeUrl)),
        );
      } catch (_) {}
    });
  }

  Future<void> tripPushDeviceInfo() async {
    TripLoggerService().tripLogInfo('TOKEN ship ${widget.tripSignal}');
    try {
      await tripCourier?.tripPutDeviceToLocalStorage(
        widget.tripSignal,
      );
    } catch (error) {
      TripLoggerService().tripLogError('pushDeviceInfo error: $error');
    }
  }

  Future<void> tripPushAppsFlyerData() async {
    try {
      await tripCourier?.tripSendRawToPage(
        widget.tripSignal,
        deepLink: tripDeepLinkFromPush,
      );
    } catch (error) {
      TripLoggerService().tripLogError('pushAppsFlyerData error: $error');
    }
  }

  void tripStartWarmProgress() {
    int tripTick = 0;
    tripWarmProgress = 0.0;

    tripWarmTimer =
        Timer.periodic(const Duration(milliseconds: 100), (Timer timer) {
          if (!mounted) return;

          setState(() {
            tripTick++;
            tripWarmProgress = tripTick / (tripWarmSeconds * 10);

            if (tripWarmProgress >= 1.0) {
              tripWarmProgress = 1.0;
              tripWarmTimer.cancel();
            }
          });
        });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      tripSleepAt = DateTime.now();
    }

    if (state == AppLifecycleState.resumed) {
      if (Platform.isIOS && tripSleepAt != null) {
        final DateTime tripNow = DateTime.now();
        final Duration tripDrift = tripNow.difference(tripSleepAt!);

        if (tripDrift > const Duration(minutes: 25)) {
          tripReboardHarbor();
        }
      }
      tripSleepAt = null;
    }
  }

  void tripReboardHarbor() {
    if (!mounted) return;

    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute<Widget>(
          builder: (BuildContext context) =>
              TripHarbor(tripSignal: widget.tripSignal),
        ),
            (Route<dynamic> route) => false,
      );
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    tripWarmTimer.cancel();
    super.dispose();
  }

  bool tripIsBareEmail(Uri uri) {
    final String tripScheme = uri.scheme;
    if (tripScheme.isNotEmpty) return false;
    final String tripRaw = uri.toString();
    return tripRaw.contains('@') && !tripRaw.contains(' ');
  }

  Uri tripToMailto(Uri uri) {
    final String tripFull = uri.toString();
    final List<String> tripParts = tripFull.split('?');
    final String tripEmail = tripParts.first;
    final Map<String, String> tripQueryParams = tripParts.length > 1
        ? Uri.splitQueryString(tripParts[1])
        : <String, String>{};

    return Uri(
      scheme: 'mailto',
      path: tripEmail,
      queryParameters: tripQueryParams.isEmpty ? null : tripQueryParams,
    );
  }

  bool tripIsPlatformLink(Uri uri) {
    final String tripScheme = uri.scheme.toLowerCase();
    if (tripSpecialSchemes.contains(tripScheme)) {
      return true;
    }

    if (tripScheme == 'http' || tripScheme == 'https') {
      final String tripHost = uri.host.toLowerCase();

      if (tripExternalHosts.contains(tripHost)) {
        return true;
      }

      if (tripHost.endsWith('t.me')) return true;
      if (tripHost.endsWith('wa.me')) return true;
      if (tripHost.endsWith('m.me')) return true;
      if (tripHost.endsWith('signal.me')) return true;
      if (tripHost.endsWith('facebook.com')) return true;
      if (tripHost.endsWith('instagram.com')) return true;
      if (tripHost.endsWith('twitter.com')) return true;
      if (tripHost.endsWith('x.com')) return true;
    }

    return false;
  }

  String tripDigitsOnly(String source) =>
      source.replaceAll(RegExp(r'[^0-9+]'), '');

  Uri tripHttpizePlatformUri(Uri uri) {
    final String tripScheme = uri.scheme.toLowerCase();

    if (tripScheme == 'tg' || tripScheme == 'telegram') {
      final Map<String, String> tripQp = uri.queryParameters;
      final String? tripDomain = tripQp['domain'];

      if (tripDomain != null && tripDomain.isNotEmpty) {
        return Uri.https(
          't.me',
          '/$tripDomain',
          <String, String>{
            if (tripQp['start'] != null) 'start': tripQp['start']!,
          },
        );
      }

      final String tripPath = uri.path.isNotEmpty ? uri.path : '';

      return Uri.https(
        't.me',
        '/$tripPath',
        uri.queryParameters.isEmpty ? null : uri.queryParameters,
      );
    }

    if ((tripScheme == 'http' || tripScheme == 'https') &&
        uri.host.toLowerCase().endsWith('t.me')) {
      return uri;
    }

    if (tripScheme == 'viber') {
      return uri;
    }

    if (tripScheme == 'whatsapp') {
      final Map<String, String> tripQp = uri.queryParameters;
      final String? tripPhone = tripQp['phone'];
      final String? tripText = tripQp['text'];

      if (tripPhone != null && tripPhone.isNotEmpty) {
        return Uri.https(
          'wa.me',
          '/${tripDigitsOnly(tripPhone)}',
          <String, String>{
            if (tripText != null && tripText.isNotEmpty) 'text': tripText,
          },
        );
      }

      return Uri.https(
        'wa.me',
        '/',
        <String, String>{
          if (tripText != null && tripText.isNotEmpty) 'text': tripText,
        },
      );
    }

    if ((tripScheme == 'http' || tripScheme == 'https') &&
        (uri.host.toLowerCase().endsWith('wa.me') ||
            uri.host.toLowerCase().endsWith('whatsapp.com'))) {
      return uri;
    }

    if (tripScheme == 'skype') {
      return uri;
    }

    if (tripScheme == 'fb-messenger') {
      final String tripPath =
      uri.pathSegments.isNotEmpty ? uri.pathSegments.join('/') : '';
      final Map<String, String> tripQp = uri.queryParameters;

      final String tripId =
          tripQp['id'] ?? tripQp['user'] ?? tripPath;

      if (tripId.isNotEmpty) {
        return Uri.https(
          'm.me',
          '/$tripId',
          uri.queryParameters.isEmpty ? null : uri.queryParameters,
        );
      }

      return Uri.https(
        'm.me',
        '/',
        uri.queryParameters.isEmpty ? null : uri.queryParameters,
      );
    }

    if (tripScheme == 'sgnl') {
      final Map<String, String> tripQp = uri.queryParameters;
      final String? tripPhone = tripQp['phone'];
      final String? tripUsername = tripQp['username'];

      if (tripPhone != null && tripPhone.isNotEmpty) {
        return Uri.https(
          'signal.me',
          '/#p/${tripDigitsOnly(tripPhone)}',
        );
      }

      if (tripUsername != null && tripUsername.isNotEmpty) {
        return Uri.https(
          'signal.me',
          '/#u/$tripUsername',
        );
      }

      final String tripPath = uri.pathSegments.join('/');
      if (tripPath.isNotEmpty) {
        return Uri.https(
          'signal.me',
          '/$tripPath',
          uri.queryParameters.isEmpty ? null : uri.queryParameters,
        );
      }

      return uri;
    }

    if (tripScheme == 'tel') {
      return Uri.parse('tel:${tripDigitsOnly(uri.path)}');
    }

    if (tripScheme == 'mailto') {
      return uri;
    }

    if (tripScheme == 'bnl') {
      final String tripNewPath = uri.path.isNotEmpty ? uri.path : '';
      return Uri.https(
        'bnl.com',
        '/$tripNewPath',
        uri.queryParameters.isEmpty ? null : uri.queryParameters,
      );
    }

    return uri;
  }

  Future<bool> tripOpenMailWeb(Uri mailto) async {
    final Uri tripGmailUri = tripGmailizeMailto(mailto);
    return tripOpenWeb(tripGmailUri);
  }

  Uri tripGmailizeMailto(Uri mailUri) {
    final Map<String, String> tripQueryParams = mailUri.queryParameters;

    final Map<String, String> tripParams = <String, String>{
      'view': 'cm',
      'fs': '1',
      if (mailUri.path.isNotEmpty) 'to': mailUri.path,
      if ((tripQueryParams['subject'] ?? '').isNotEmpty)
        'su': tripQueryParams['subject']!,
      if ((tripQueryParams['body'] ?? '').isNotEmpty)
        'body': tripQueryParams['body']!,
      if ((tripQueryParams['cc'] ?? '').isNotEmpty)
        'cc': tripQueryParams['cc']!,
      if ((tripQueryParams['bcc'] ?? '').isNotEmpty)
        'bcc': tripQueryParams['bcc']!,
    };

    return Uri.https('mail.google.com', '/mail/', tripParams);
  }

  Future<bool> tripOpenWeb(Uri uri) async {
    try {
      if (await launchUrl(
        uri,
        mode: LaunchMode.inAppBrowserView,
      )) {
        return true;
      }

      return await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
    } catch (error) {
      debugPrint('openInAppBrowser error: $error; url=$uri');
      try {
        return await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
      } catch (_) {
        return false;
      }
    }
  }

  Future<bool> tripOpenExternal(Uri uri) async {
    try {
      return await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
    } catch (error) {
      debugPrint('openExternal error: $error; url=$uri');
      return false;
    }
  }

  void _handleServerSavedata(String savedata) {
    debugPrint('onServerResponse savedata: $savedata');

    if (savedata == 'false') {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute<Widget>(
          builder: (BuildContext context) => TripFishCalendarHelpLite(),
        ),
            (Route<dynamic> route) => false,
      );
    } else if (savedata == 'true') {
      // остаёмся на вебе
    }
  }

  @override
  Widget build(BuildContext context) {
    tripBindNotificationTap();

    Widget tripContent = Stack(
      children: <Widget>[
        if (tripCoverVisible)
          const TripPalmLoader()
        else
          Container(
            color: Colors.black,
            child: Stack(
              children: <Widget>[
                InAppWebView(
                  key: ValueKey<int>(tripWebViewKeyCounter),
                  initialSettings: InAppWebViewSettings(
                    javaScriptEnabled: true,
                    disableDefaultErrorPage: true,
                    mediaPlaybackRequiresUserGesture: false,
                    allowsInlineMediaPlayback: true,
                    allowsPictureInPictureMediaPlayback: true,
                    useOnDownloadStart: true,
                    javaScriptCanOpenWindowsAutomatically: true,
                    useShouldOverrideUrlLoading: true,
                    supportMultipleWindows: true,
                    transparentBackground: true,
                  ),
                  initialUrlRequest: URLRequest(
                    url: WebUri(tripHomeUrl),
                  ),
                  onWebViewCreated: (InAppWebViewController controller) {
                    tripWebViewController = controller;

                    tripBosunViewModel ??= TripBosunViewModel(
                      tripDeviceProfile: tripDeviceProfile,
                      tripAnalyticsSpy: tripAnalyticsSpyService,
                    );

                    tripCourier ??= TripCourierService(
                      tripBosun: tripBosunViewModel!,
                      tripGetWebViewController: () => tripWebViewController,
                    );

                    controller.addJavaScriptHandler(
                      handlerName: 'onServerResponse',
                      callback: (List<dynamic> args) {
                        debugPrint('onServerResponse raw args: $args');

                        if (args.isEmpty) return null;

                        try {
                          if (args[0] is Map) {
                            final dynamic tripRaw =
                            (args[0] as Map)['savedata'];

                            print("saveDATA " + tripRaw.toString());
                            _handleServerSavedata(
                                tripRaw?.toString() ?? '');
                          } else if (args[0] is String) {
                            _handleServerSavedata(args[0] as String);
                          } else if (args[0] is bool) {
                            _handleServerSavedata(
                                (args[0] as bool).toString());
                          }
                        } catch (e, st) {
                          debugPrint(
                              'onServerResponse error: $e\n$st');
                        }

                        return null;
                      },
                    );
                  },
                  onLoadStart: (
                      InAppWebViewController controller,
                      Uri? uri,
                      ) async {
                    setState(() {
                      tripStartLoadTimestamp =
                          DateTime.now().millisecondsSinceEpoch;
                    });

                    final Uri? tripViewUri = uri;
                    if (tripViewUri != null) {
                      if (tripIsBareEmail(tripViewUri)) {
                        try {
                          await controller.stopLoading();
                        } catch (_) {}
                        final Uri tripMailto =
                        tripToMailto(tripViewUri);
                        await tripOpenMailWeb(tripMailto);
                        return;
                      }

                      final String tripScheme =
                      tripViewUri.scheme.toLowerCase();
                      if (tripScheme != 'http' &&
                          tripScheme != 'https') {
                        try {
                          await controller.stopLoading();
                        } catch (_) {}
                      }
                    }
                  },
                  onLoadError: (
                      InAppWebViewController controller,
                      Uri? uri,
                      int code,
                      String message,
                      ) async {
                    final int tripNow =
                        DateTime.now().millisecondsSinceEpoch;
                    final String tripEvent =
                        'InAppWebViewError(code=$code, message=$message)';

                    await tripPostStat(
                      event: tripEvent,
                      timeStart: tripNow,
                      timeFinish: tripNow,
                      url: uri?.toString() ?? '',
                      appSid: tripAnalyticsSpyService.tripAppsFlyerUid,
                      firstPageLoadTs: tripFirstPageTimestamp,
                    );
                  },
                  onReceivedError: (
                      InAppWebViewController controller,
                      WebResourceRequest request,
                      WebResourceError error,
                      ) async {
                    final int tripNow =
                        DateTime.now().millisecondsSinceEpoch;
                    final String tripDescription =
                    (error.description ?? '').toString();
                    final String tripEvent =
                        'WebResourceError(code=$error, message=$tripDescription)';

                    await tripPostStat(
                      event: tripEvent,
                      timeStart: tripNow,
                      timeFinish: tripNow,
                      url: request.url?.toString() ?? '',
                      appSid: tripAnalyticsSpyService.tripAppsFlyerUid,
                      firstPageLoadTs: tripFirstPageTimestamp,
                    );
                  },
                  onLoadStop: (
                      InAppWebViewController controller,
                      Uri? uri,
                      ) async {
                    await tripPushDeviceInfo();
                    await tripPushAppsFlyerData();

                    setState(() {
                      tripCurrentUrl = uri.toString();
                    });

                    Future<void>.delayed(
                      const Duration(seconds: 20),
                          () {
                        tripSendLoadedOnce(
                          url: tripCurrentUrl.toString(),
                          timestart: tripStartLoadTimestamp,
                        );
                      },
                    );
                  },
                  shouldOverrideUrlLoading: (
                      InAppWebViewController controller,
                      NavigationAction action,
                      ) async {
                    final Uri? tripUri = action.request.url;
                    if (tripUri == null) {
                      return NavigationActionPolicy.ALLOW;
                    }

                    if (tripIsBareEmail(tripUri)) {
                      final Uri tripMailto = tripToMailto(tripUri);
                      await tripOpenMailWeb(tripMailto);
                      return NavigationActionPolicy.CANCEL;
                    }

                    final String tripScheme =
                    tripUri.scheme.toLowerCase();

                    if (tripScheme == 'mailto') {
                      await tripOpenMailWeb(tripUri);
                      return NavigationActionPolicy.CANCEL;
                    }

                    if (tripScheme == 'tel') {
                      await launchUrl(
                        tripUri,
                        mode: LaunchMode.externalApplication,
                      );
                      return NavigationActionPolicy.CANCEL;
                    }

                    final String tripHost =
                    tripUri.host.toLowerCase();
                    final bool tripIsSocial = tripHost
                        .endsWith('facebook.com') ||
                        tripHost.endsWith('instagram.com') ||
                        tripHost.endsWith('twitter.com') ||
                        tripHost.endsWith('x.com');

                    if (tripIsSocial) {
                      await tripOpenExternal(tripUri);
                      return NavigationActionPolicy.CANCEL;
                    }

                    if (tripIsPlatformLink(tripUri)) {
                      final Uri tripWebUri =
                      tripHttpizePlatformUri(tripUri);
                      await tripOpenExternal(tripWebUri);
                      return NavigationActionPolicy.CANCEL;
                    }

                    if (tripScheme != 'http' &&
                        tripScheme != 'https') {
                      return NavigationActionPolicy.CANCEL;
                    }

                    return NavigationActionPolicy.ALLOW;
                  },
                  onCreateWindow: (
                      InAppWebViewController controller,
                      CreateWindowAction request,
                      ) async {
                    final Uri? tripUri = request.request.url;
                    if (tripUri == null) {
                      return false;
                    }

                    if (tripIsBareEmail(tripUri)) {
                      final Uri tripMailto = tripToMailto(tripUri);
                      await tripOpenMailWeb(tripMailto);
                      return false;
                    }

                    final String tripScheme =
                    tripUri.scheme.toLowerCase();

                    if (tripScheme == 'mailto') {
                      await tripOpenMailWeb(tripUri);
                      return false;
                    }

                    if (tripScheme == 'tel') {
                      await launchUrl(
                        tripUri,
                        mode: LaunchMode.externalApplication,
                      );
                      return false;
                    }

                    final String tripHost =
                    tripUri.host.toLowerCase();
                    final bool tripIsSocial = tripHost
                        .endsWith('facebook.com') ||
                        tripHost.endsWith('instagram.com') ||
                        tripHost.endsWith('twitter.com') ||
                        tripHost.endsWith('x.com');

                    if (tripIsSocial) {
                      await tripOpenExternal(tripUri);
                      return false;
                    }

                    if (tripIsPlatformLink(tripUri)) {
                      final Uri tripWebUri =
                      tripHttpizePlatformUri(tripUri);
                      await tripOpenExternal(tripWebUri);
                      return false;
                    }

                    if (tripScheme == 'http' ||
                        tripScheme == 'https') {
                      controller.loadUrl(
                        urlRequest: URLRequest(
                          url: WebUri(tripUri.toString()),
                        ),
                      );
                    }

                    return false;
                  },
                  onDownloadStartRequest: (
                      InAppWebViewController controller,
                      DownloadStartRequest req,
                      ) async {
                    await tripOpenExternal(req.url);
                  },
                ),
                Visibility(
                  visible: !tripVeilVisible,
                  child: const TripPalmLoader(),
                ),
              ],
            ),
          ),
      ],
    );

    if (tripUseSafeArea) {
      tripContent = SafeArea(child: tripContent);
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SizedBox.expand(
          child: ColoredBox(
            color: Colors.black,
            child: tripContent,
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// main()
// ============================================================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(tripFcmBackgroundHandler);

  if (Platform.isAndroid) {
    await InAppWebViewController.setWebContentsDebuggingEnabled(true);
  }

  tz_data.initializeTimeZones();

  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: TripHall(),
    ),
  );
}