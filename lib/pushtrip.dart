import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:appsflyer_sdk/appsflyer_sdk.dart'
    show AppsFlyerOptions, AppsflyerSdk;
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show MethodCall, MethodChannel, SystemUiOverlayStyle;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

// Если эти классы есть в main.dart – оставь импорт.
import 'main.dart' show MafiaHarbor, CaptainHarbor, BillHarbor;

// ============================================================================
// Trip инфраструктура и паттерны (старая Gold инфраструктура)
// ============================================================================

class TripLogger {
  const TripLogger();

  void tripLogInfo(Object message) => debugPrint('[WheelLogger] $message');
  void tripLogWarn(Object message) => debugPrint('[WheelLogger/WARN] $message');
  void tripLogError(Object message) => debugPrint('[WheelLogger/ERR] $message');
}

class TripVault {
  static final TripVault tripInstance = TripVault._tripInternal();
  TripVault._tripInternal();
  factory TripVault() => tripInstance;

  final TripLogger tripLogger = const TripLogger();
}

// ============================================================================
// Константы (статистика/кеш)
// ============================================================================

const String kGoldLuxuryLoadedOnceKey = 'wheel_loaded_once';
const String kGoldLuxuryStatEndpoint = 'https://getgame.portalroullete.bar/stat';
const String kGoldLuxuryCachedFcmKey = 'wheel_cached_fcm';

// ============================================================================
// Утилиты: TripKit (бывший GoldLuxuryKit / BlocRusKit)
// ============================================================================

class TripKit {
  static bool tripLooksLikeBareMail(Uri tripUri) {
    final String tripScheme = tripUri.scheme;
    if (tripScheme.isNotEmpty) return false;
    final String tripRaw = tripUri.toString();
    return tripRaw.contains('@') && !tripRaw.contains(' ');
  }

  static Uri tripToMailto(Uri tripUri) {
    final String tripFull = tripUri.toString();
    final List<String> tripBits = tripFull.split('?');
    final String tripWho = tripBits.first;
    final Map<String, String> tripQuery =
    tripBits.length > 1 ? Uri.splitQueryString(tripBits[1]) : <String, String>{};
    return Uri(
      scheme: 'mailto',
      path: tripWho,
      queryParameters: tripQuery.isEmpty ? null : tripQuery,
    );
  }

  static Uri tripGmailize(Uri tripMailUri) {
    final Map<String, String> tripQp = tripMailUri.queryParameters;
    final Map<String, String> tripParams = <String, String>{
      'view': 'cm',
      'fs': '1',
      if (tripMailUri.path.isNotEmpty) 'to': tripMailUri.path,
      if ((tripQp['subject'] ?? '').isNotEmpty) 'su': tripQp['subject']!,
      if ((tripQp['body'] ?? '').isNotEmpty) 'body': tripQp['body']!,
      if ((tripQp['cc'] ?? '').isNotEmpty) 'cc': tripQp['cc']!,
      if ((tripQp['bcc'] ?? '').isNotEmpty) 'bcc': tripQp['bcc']!,
    };
    return Uri.https('mail.google.com', '/mail/', tripParams);
  }

  static String tripDigitsOnly(String tripSource) =>
      tripSource.replaceAll(RegExp(r'[^0-9+]'), '');
}

// ============================================================================
// Сервис открытия ссылок: TripLinker (бывший GoldLuxuryLinker)
// ============================================================================

class TripLinker {
  static Future<bool> tripOpen(Uri tripUri) async {
    try {
      if (await launchUrl(
        tripUri,
        mode: LaunchMode.inAppBrowserView,
      )) {
        return true;
      }
      return await launchUrl(
        tripUri,
        mode: LaunchMode.externalApplication,
      );
    } catch (tripError) {
      debugPrint('WheelLinker error: $tripError; url=$tripUri');
      try {
        return await launchUrl(
          tripUri,
          mode: LaunchMode.externalApplication,
        );
      } catch (_) {
        return false;
      }
    }
  }
}

// ============================================================================
// FCM Background Handler (бывший blocRusBgDealer / GoldLuxury handler)
// ============================================================================

@pragma('vm:entry-point')
Future<void> tripFcmBackgroundHandler(RemoteMessage tripMessage) async {
  debugPrint("Spin ID: ${tripMessage.messageId}");
  debugPrint("Spin Data: ${tripMessage.data}");
}

// ============================================================================
// TripDeviceProfile: информация об устройстве (бывший GoldLuxuryDeviceProfile)
// ============================================================================

class TripDeviceProfile {
  String? tripDeviceId;
  String? tripSessionId = 'wheel-one-off';
  String? tripPlatformKind;
  String? tripOsBuild;
  String? tripAppVersion;
  String? tripLocaleCode;
  String? tripTimezoneName;
  bool tripPushEnabled = true;

  Future<void> tripInitialize() async {
    final DeviceInfoPlugin tripInfoPlugin = DeviceInfoPlugin();

    if (Platform.isAndroid) {
      final AndroidDeviceInfo tripAndroidInfo = await tripInfoPlugin.androidInfo;
      tripDeviceId = tripAndroidInfo.id;
      tripPlatformKind = 'android';
      tripOsBuild = tripAndroidInfo.version.release;
    } else if (Platform.isIOS) {
      final IosDeviceInfo tripIosInfo = await tripInfoPlugin.iosInfo;
      tripDeviceId = tripIosInfo.identifierForVendor;
      tripPlatformKind = 'ios';
      tripOsBuild = tripIosInfo.systemVersion;
    }

    final PackageInfo tripPackageInfo = await PackageInfo.fromPlatform();
    tripAppVersion = tripPackageInfo.version;
    tripLocaleCode = Platform.localeName.split('_').first;
    tripTimezoneName = timezone.local.name;
    tripSessionId = 'wheel-${DateTime.now().millisecondsSinceEpoch}';
  }

  Map<String, dynamic> tripAsMap({String? fcmToken}) => {
    'fcm_token': fcmToken ?? 'missing_token',
    'device_id': tripDeviceId ?? 'missing_id',
    'app_name': 'joiler',
    'instance_id': tripSessionId ?? 'missing_session',
    'platform': tripPlatformKind ?? 'missing_system',
    'os_version': tripOsBuild ?? 'missing_build',
    'app_version': tripAppVersion ?? 'missing_app',
    'language': tripLocaleCode ?? 'en',
    'timezone': tripTimezoneName ?? 'UTC',
    'push_enabled': tripPushEnabled,
  };
}

// ============================================================================
// AppsFlyer шпион: TripSpy (бывший GoldLuxurySpy)
// ============================================================================

class TripSpy {
  AppsFlyerOptions? tripOptions;
  AppsflyerSdk? tripSdk;

  String tripAppsFlyerUid = '';
  String tripAppsFlyerData = '';

  void tripStart({VoidCallback? tripOnUpdate}) {
    final AppsFlyerOptions tripOpts = AppsFlyerOptions(
      afDevKey: 'qsBLmy7dAXDQhowM8V3ca4',
      appId: '6756072063',
      showDebug: true,
      timeToWaitForATTUserAuthorization: 0,
    );

    tripOptions = tripOpts;
    tripSdk = AppsflyerSdk(tripOpts);

    tripSdk?.initSdk(
      registerConversionDataCallback: true,
      registerOnAppOpenAttributionCallback: true,
      registerOnDeepLinkingCallback: true,
    );

    tripSdk?.startSDK(
      onSuccess: () => TripVault().tripLogger.tripLogInfo('WheelSpy started'),
      onError: (tripCode, tripMsg) =>
          TripVault().tripLogger.tripLogError('WheelSpy error $tripCode: $tripMsg'),
    );

    tripSdk?.onInstallConversionData((tripValue) {
      tripAppsFlyerData = tripValue.toString();
      tripOnUpdate?.call();
    });

    tripSdk?.getAppsFlyerUID().then((tripValue) {
      tripAppsFlyerUid = tripValue.toString();
      tripOnUpdate?.call();
    });
  }
}

// ============================================================================
// Мост для FCM токена: TripFcmBridge (бывший GoldLuxuryFcmBridge)
// ============================================================================

class TripFcmBridge {
  final TripLogger tripLog = const TripLogger();
  String? tripToken;
  final List<void Function(String)> tripWaiters = <void Function(String)>[];

  String? get tripCurrentToken => tripToken;

  TripFcmBridge() {
    const MethodChannel('com.example.fcm/token')
        .setMethodCallHandler((MethodCall tripCall) async {
      if (tripCall.method == 'setToken') {
        final String tripTokenString = tripCall.arguments as String;
        if (tripTokenString.isNotEmpty) {
          tripSetToken(tripTokenString);
        }
      }
    });

    tripRestoreToken();
  }

  Future<void> tripRestoreToken() async {
    try {
      final SharedPreferences tripPrefs = await SharedPreferences.getInstance();
      final String? tripCached = tripPrefs.getString(kGoldLuxuryCachedFcmKey);
      if (tripCached != null && tripCached.isNotEmpty) {
        tripSetToken(tripCached, notify: false);
      }
    } catch (_) {}
  }

  Future<void> tripPersistToken(String tripNewToken) async {
    try {
      final SharedPreferences tripPrefs = await SharedPreferences.getInstance();
      await tripPrefs.setString(kGoldLuxuryCachedFcmKey, tripNewToken);
    } catch (_) {}
  }

  void tripSetToken(
      String tripNewToken, {
        bool notify = true,
      }) {
    tripToken = tripNewToken;
    tripPersistToken(tripNewToken);
    if (notify) {
      for (final void Function(String) tripCallback
      in List<void Function(String)>.from(tripWaiters)) {
        try {
          tripCallback(tripNewToken);
        } catch (tripErr) {
          tripLog.tripLogWarn('fcm waiter error: $tripErr');
        }
      }
      tripWaiters.clear();
    }
  }

  Future<void> tripWaitForToken(
      Function(String tripTokenValue) tripOnToken,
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

      tripWaiters.add(tripOnToken);
    } catch (tripErr) {
      tripLog.tripLogError('wheelWaitToken error: $tripErr');
    }
  }
}

// ============================================================================
// Loader: TripPalmLoader (пальма тиффани с падающими кружками)
// ============================================================================

class TripPalmLoader extends StatefulWidget {
  const TripPalmLoader({Key? key}) : super(key: key);

  @override
  State<TripPalmLoader> createState() => _TripPalmLoaderState();
}

class _TripPalmLoaderState extends State<TripPalmLoader>
    with SingleTickerProviderStateMixin {
  late AnimationController tripPalmController;
  late Animation<double> tripSwingAnimation;
  late Animation<double> tripCircleFallAnimation;

  @override
  void initState() {
    super.initState();

    tripPalmController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();

    tripSwingAnimation = CurvedAnimation(
      parent: tripPalmController,
      curve: Curves.easeInOut,
    );

    tripCircleFallAnimation = CurvedAnimation(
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

    return Scaffold(
      backgroundColor: Colors.black,
      body: Container(
        color: tripBackground,
        child: Center(
          child: AnimatedBuilder(
            animation: tripPalmController,
            builder: (BuildContext context, Widget? child) {
              final double tripSwingValue =
              (math.sin(tripSwingAnimation.value * 2 * math.pi) * 0.15);
              final double tripFallValue = tripCircleFallAnimation.value;

              return SizedBox(
                width: 220,
                height: 260,
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    // Падающие кружки
                    Positioned(
                      top: 120 + 80 * tripFallValue,
                      left: 80 + 20 * math.sin(tripFallValue * 2 * math.pi),
                      child: const _TripFallingCircle(
                        tripRadius: 6,
                        tripColor: tripTiffany,
                      ),
                    ),
                    Positioned(
                      top: 120 + 60 * ((tripFallValue + 0.3) % 1.0),
                      right: 80 + 10 * math.cos(tripFallValue * 2 * math.pi),
                      child: _TripFallingCircle(
                        tripRadius: 4,
                        tripColor: tripTiffany.withOpacity(0.7),
                      ),
                    ),
                    Positioned(
                      top: 120 + 70 * ((tripFallValue + 0.6) % 1.0),
                      left: 110 + 15 * math.sin(tripFallValue * 2 * math.pi),
                      child: _TripFallingCircle(
                        tripRadius: 5,
                        tripColor: tripTiffany.withOpacity(0.5),
                      ),
                    ),

                    // Пальма
                    Transform.rotate(
                      angle: tripSwingValue,
                      alignment: Alignment.bottomCenter,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          // Листья
                          Stack(
                            alignment: Alignment.center,
                            children: const <Widget>[
                              _TripPalmLeaf(
                                tripAngle: -0.6,
                                tripColor: tripTiffany,
                              ),
                              _TripPalmLeaf(
                                tripAngle: -0.2,
                                tripColor: tripTiffany,
                              ),
                              _TripPalmLeaf(
                                tripAngle: 0.2,
                                tripColor: tripTiffany,
                              ),
                              _TripPalmLeaf(
                                tripAngle: 0.6,
                                tripColor: tripTiffany,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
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
                          // Основание
                          Container(
                            width: 120,
                            height: 8,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(50),
                              color: Colors.white.withOpacity(0.06),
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
      ),
    );
  }
}

class _TripFallingCircle extends StatelessWidget {
  final double tripRadius;
  final Color tripColor;

  const _TripFallingCircle({
    required this.tripRadius,
    required this.tripColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: tripRadius * 2,
      height: tripRadius * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: tripColor,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: tripColor.withOpacity(0.7),
            blurRadius: 10,
            spreadRadius: 1,
          ),
        ],
      ),
    );
  }
}

class _TripPalmLeaf extends StatelessWidget {
  final double tripAngle;
  final Color tripColor;

  const _TripPalmLeaf({
    required this.tripAngle,
    required this.tripColor,
  });

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: tripAngle,
      child: Container(
        width: 90,
        height: 24,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(40),
          gradient: LinearGradient(
            colors: <Color>[
              tripColor.withOpacity(0.2),
              tripColor,
            ],
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: tripColor.withOpacity(0.4),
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
// Статистика (бывший goldLuxuryFinalUrl / goldLuxuryPostStat)
// ============================================================================

Future<String> tripFinalUrl(
    String tripStartUrl, {
      int tripMaxHops = 10,
    }) async {
  final HttpClient tripClient = HttpClient();

  try {
    Uri tripCurrentUri = Uri.parse(tripStartUrl);

    for (int tripI = 0; tripI < tripMaxHops; tripI++) {
      final HttpClientRequest tripRequest =
      await tripClient.getUrl(tripCurrentUri);
      tripRequest.followRedirects = false;
      final HttpClientResponse tripResponse = await tripRequest.close();

      if (tripResponse.isRedirect) {
        final String? tripLoc =
        tripResponse.headers.value(HttpHeaders.locationHeader);
        if (tripLoc == null || tripLoc.isEmpty) break;

        final Uri tripNextUri = Uri.parse(tripLoc);
        tripCurrentUri =
        tripNextUri.hasScheme ? tripNextUri : tripCurrentUri.resolveUri(tripNextUri);
        continue;
      }

      return tripCurrentUri.toString();
    }

    return tripCurrentUri.toString();
  } catch (tripError) {
    debugPrint('wheelFinalUrl error: $tripError');
    return tripStartUrl;
  } finally {
    tripClient.close(force: true);
  }
}

Future<void> tripPostStat({
  required String event,
  required int timeStart,
  required String url,
  required int timeFinish,
  required String appSid,
  int? firstPageTs,
}) async {
  try {
    final String tripResolvedUrl = await tripFinalUrl(url);
    final Map<String, dynamic> tripPayload = <String, dynamic>{
      'event': event,
      'timestart': timeStart,
      'timefinsh': timeFinish,
      'url': tripResolvedUrl,
      'appleID': '6755681349',
      'open_count': '$appSid/$timeStart',
    };

    debugPrint('wheelStat $tripPayload');

    final http.Response tripResp = await http.post(
      Uri.parse('$kGoldLuxuryStatEndpoint/$appSid'),
      headers: <String, String>{
        'Content-Type': 'application/json',
      },
      body: jsonEncode(tripPayload),
    );

    debugPrint('wheelStat resp=${tripResp.statusCode} body=${tripResp.body}');
  } catch (tripError) {
    debugPrint('wheelPostStat error: $tripError');
  }
}

// ============================================================================
// WebView-экран: TripTableView (бывший GoldLuxuryTableView / BlocRusTableView)
// ============================================================================

class TripTableView extends StatefulWidget with WidgetsBindingObserver {
  String startingUrl;
  TripTableView(this.startingUrl, {super.key});

  @override
  State<TripTableView> createState() => _TripTableViewState(startingUrl);
}

class _TripTableViewState extends State<TripTableView>
    with WidgetsBindingObserver {
  _TripTableViewState(this.tripCurrentUrl);

  final TripVault tripVault = TripVault();

  late InAppWebViewController tripWebViewController;
  String? tripPushToken;
  final TripDeviceProfile tripDeviceProfile = TripDeviceProfile();
  final TripSpy tripSpy = TripSpy();

  bool tripOverlayBusy = false;
  String tripCurrentUrl;
  DateTime? tripLastPausedAt;

  bool tripLoadedOnceSent = false;
  int? tripFirstPageTimestamp;
  int tripStartLoadTimestamp = 0;

  final Set<String> tripExternalHosts = <String>{
    't.me',
    'telegram.me',
    'telegram.dog',
    'wa.me',
    'api.whatsapp.com',
    'chat.whatsapp.com',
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

  final Set<String> tripExternalSchemes = <String>{
    'tg',
    'telegram',
    'whatsapp',
    'bnl',
    'fb-messenger',
    'sgnl',
    'tel',
    'mailto',
  };

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);
    FirebaseMessaging.onBackgroundMessage(tripFcmBackgroundHandler);

    tripFirstPageTimestamp = DateTime.now().millisecondsSinceEpoch;

    tripInitPushAndGetToken();
    tripDeviceProfile.tripInitialize();
    tripWireForegroundPushHandlers();
    tripBindPlatformNotificationTap();
    tripSpy.tripStart(tripOnUpdate: () {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState tripState) {
    if (tripState == AppLifecycleState.paused) {
      tripLastPausedAt = DateTime.now();
    }
    if (tripState == AppLifecycleState.resumed) {
      if (Platform.isIOS && tripLastPausedAt != null) {
        final DateTime tripNow = DateTime.now();
        final Duration tripDrift = tripNow.difference(tripLastPausedAt!);
        if (tripDrift > const Duration(minutes: 25)) {
          tripForceReloadToLobby();
        }
      }
      tripLastPausedAt = null;
    }
  }

  void tripForceReloadToLobby() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((Duration tripDuration) {
      if (!mounted) return;
      // Здесь можно вернуть в лобби (MafiaHarbor / CaptainHarbor / BillHarbor),
      // если нужно.
    });
  }

  // --------------------------------------------------------------------------
  // Push / FCM
  // --------------------------------------------------------------------------

  void tripWireForegroundPushHandlers() {
    FirebaseMessaging.onMessage.listen((RemoteMessage tripMsg) {
      if (tripMsg.data['uri'] != null) {
        tripNavigateTo(tripMsg.data['uri'].toString());
      } else {
        tripReturnToCurrentUrl();
      }
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage tripMsg) {
      if (tripMsg.data['uri'] != null) {
        tripNavigateTo(tripMsg.data['uri'].toString());
      } else {
        tripReturnToCurrentUrl();
      }
    });
  }

  void tripNavigateTo(String tripNewUrl) async {
    await tripWebViewController.loadUrl(
      urlRequest: URLRequest(url: WebUri(tripNewUrl)),
    );
  }

  void tripReturnToCurrentUrl() async {
    Future<void>.delayed(const Duration(seconds: 3), () {
      tripWebViewController.loadUrl(
        urlRequest: URLRequest(url: WebUri(tripCurrentUrl)),
      );
    });
  }

  Future<void> tripInitPushAndGetToken() async {
    final FirebaseMessaging tripFm = FirebaseMessaging.instance;
    await tripFm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    tripPushToken = await tripFm.getToken();
  }

  // --------------------------------------------------------------------------
  // Привязка канала: тап по уведомлению из native
  // --------------------------------------------------------------------------

  void tripBindPlatformNotificationTap() {
    MethodChannel('com.example.fcm/notification')
        .setMethodCallHandler((MethodCall tripCall) async {
      if (tripCall.method == "onNotificationTap") {
        final Map<String, dynamic> tripPayload =
        Map<String, dynamic>.from(tripCall.arguments);
        debugPrint("URI from platform tap: ${tripPayload['uri']}");
        final String? tripUriString = tripPayload["uri"]?.toString();
        if (tripUriString != null && !tripUriString.contains("Нет URI")) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute<Widget>(
              builder: (BuildContext tripContext) =>
                  TripTableView(tripUriString),
            ),
                (Route<dynamic> tripRoute) => false,
          );
        }
      }
    });
  }

  // --------------------------------------------------------------------------
  // UI
  // --------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    tripBindPlatformNotificationTap();

    final bool tripIsDark =
        MediaQuery.of(context).platformBrightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: tripIsDark ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: <Widget>[
            InAppWebView(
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
              ),
              initialUrlRequest: URLRequest(
                url: WebUri(tripCurrentUrl),
              ),
              onWebViewCreated: (InAppWebViewController tripController) {
                tripWebViewController = tripController;

                tripWebViewController.addJavaScriptHandler(
                  handlerName: 'onServerResponse',
                  callback: (List<dynamic> tripArgs) {
                    tripVault.tripLogger.tripLogInfo("JS Args: $tripArgs");
                    try {
                      return tripArgs
                          .reduce((dynamic tripV, dynamic tripE) => tripV + tripE);
                    } catch (_) {
                      return tripArgs.toString();
                    }
                  },
                );
              },
              onLoadStart: (
                  InAppWebViewController tripController,
                  Uri? tripUri,
                  ) async {
                tripStartLoadTimestamp =
                    DateTime.now().millisecondsSinceEpoch;

                if (tripUri != null) {
                  if (TripKit.tripLooksLikeBareMail(tripUri)) {
                    try {
                      await tripController.stopLoading();
                    } catch (_) {}
                    final Uri tripMailto = TripKit.tripToMailto(tripUri);
                    await TripLinker.tripOpen(
                      TripKit.tripGmailize(tripMailto),
                    );
                    return;
                  }

                  final String tripScheme = tripUri.scheme.toLowerCase();
                  if (tripScheme != 'http' && tripScheme != 'https') {
                    try {
                      await tripController.stopLoading();
                    } catch (_) {}
                  }
                }
              },
              onLoadStop: (
                  InAppWebViewController tripController,
                  Uri? tripUri,
                  ) async {
                await tripController.evaluateJavascript(
                  source: "console.log('Hello from Roulette JS!');",
                );

                setState(() {
                  tripCurrentUrl = tripUri?.toString() ?? tripCurrentUrl;
                });

                Future<void>.delayed(const Duration(seconds: 20), () {
                  tripSendLoadedOnce();
                });
              },
              shouldOverrideUrlLoading: (
                  InAppWebViewController tripController,
                  NavigationAction tripNav,
                  ) async {
                final Uri? tripUri = tripNav.request.url;
                if (tripUri == null) {
                  return NavigationActionPolicy.ALLOW;
                }

                if (TripKit.tripLooksLikeBareMail(tripUri)) {
                  final Uri tripMailto = TripKit.tripToMailto(tripUri);
                  await TripLinker.tripOpen(
                    TripKit.tripGmailize(tripMailto),
                  );
                  return NavigationActionPolicy.CANCEL;
                }

                final String tripScheme = tripUri.scheme.toLowerCase();

                if (tripScheme == 'mailto') {
                  await TripLinker.tripOpen(
                    TripKit.tripGmailize(tripUri),
                  );
                  return NavigationActionPolicy.CANCEL;
                }

                if (tripScheme == 'tel') {
                  await launchUrl(
                    tripUri,
                    mode: LaunchMode.externalApplication,
                  );
                  return NavigationActionPolicy.CANCEL;
                }

                final String tripHost = tripUri.host.toLowerCase();
                final bool tripIsSocial = tripHost.endsWith('facebook.com') ||
                    tripHost.endsWith('instagram.com') ||
                    tripHost.endsWith('twitter.com') ||
                    tripHost.endsWith('x.com');

                if (tripIsSocial) {
                  await TripLinker.tripOpen(tripUri);
                  return NavigationActionPolicy.CANCEL;
                }

                if (tripIsExternalDestination(tripUri)) {
                  final Uri tripMapped = tripMapExternalToHttp(tripUri);
                  await TripLinker.tripOpen(tripMapped);
                  return NavigationActionPolicy.CANCEL;
                }

                if (tripScheme != 'http' && tripScheme != 'https') {
                  return NavigationActionPolicy.CANCEL;
                }

                return NavigationActionPolicy.ALLOW;
              },
              onCreateWindow: (
                  InAppWebViewController tripController,
                  CreateWindowAction tripReq,
                  ) async {
                final Uri? tripUrl = tripReq.request.url;
                if (tripUrl == null) return false;

                if (TripKit.tripLooksLikeBareMail(tripUrl)) {
                  final Uri tripMail = TripKit.tripToMailto(tripUrl);
                  await TripLinker.tripOpen(
                    TripKit.tripGmailize(tripMail),
                  );
                  return false;
                }

                final String tripScheme = tripUrl.scheme.toLowerCase();

                if (tripScheme == 'mailto') {
                  await TripLinker.tripOpen(
                    TripKit.tripGmailize(tripUrl),
                  );
                  return false;
                }

                if (tripScheme == 'tel') {
                  await launchUrl(
                    tripUrl,
                    mode: LaunchMode.externalApplication,
                  );
                  return false;
                }

                final String tripHost = tripUrl.host.toLowerCase();
                final bool tripIsSocial = tripHost.endsWith('facebook.com') ||
                    tripHost.endsWith('instagram.com') ||
                    tripHost.endsWith('twitter.com') ||
                    tripHost.endsWith('x.com');

                if (tripIsSocial) {
                  await TripLinker.tripOpen(tripUrl);
                  return false;
                }

                if (tripIsExternalDestination(tripUrl)) {
                  final Uri tripMapped = tripMapExternalToHttp(tripUrl);
                  await TripLinker.tripOpen(tripMapped);
                  return false;
                }

                if (tripScheme == 'http' || tripScheme == 'https') {
                  tripController.loadUrl(
                    urlRequest: URLRequest(url: WebUri(tripUrl.toString())),
                  );
                }

                return false;
              },
            ),
            if (tripOverlayBusy)
              const Positioned.fill(
                child: ColoredBox(
                  color: Colors.black87,
                  child: Center(
                    child: TripPalmLoader(),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ========================================================================
  // Внешние “столы” (протоколы/мессенджеры/соцсети)
  // ========================================================================

  bool tripIsExternalDestination(Uri tripUri) {
    final String tripScheme = tripUri.scheme.toLowerCase();
    if (tripExternalSchemes.contains(tripScheme)) {
      return true;
    }

    if (tripScheme == 'http' || tripScheme == 'https') {
      final String tripHost = tripUri.host.toLowerCase();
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

  Uri tripMapExternalToHttp(Uri tripUri) {
    final String tripScheme = tripUri.scheme.toLowerCase();

    if (tripScheme == 'tg' || tripScheme == 'telegram') {
      final Map<String, String> tripQp = tripUri.queryParameters;
      final String? tripDomain = tripQp['domain'];
      if (tripDomain != null && tripDomain.isNotEmpty) {
        return Uri.https('t.me', '/$tripDomain', <String, String>{
          if (tripQp['start'] != null) 'start': tripQp['start']!,
        });
      }
      final String tripPath = tripUri.path.isNotEmpty ? tripUri.path : '';
      return Uri.https(
        't.me',
        '/$tripPath',
        tripUri.queryParameters.isEmpty ? null : tripUri.queryParameters,
      );
    }

    if (tripScheme == 'whatsapp') {
      final Map<String, String> tripQp = tripUri.queryParameters;
      final String? tripPhone = tripQp['phone'];
      final String? tripText = tripQp['text'];
      if (tripPhone != null && tripPhone.isNotEmpty) {
        return Uri.https(
          'wa.me',
          '/${TripKit.tripDigitsOnly(tripPhone)}',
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

    if (tripScheme == 'bnl') {
      final String tripNewPath = tripUri.path.isNotEmpty ? tripUri.path : '';
      return Uri.https(
        'bnl.com',
        '/$tripNewPath',
        tripUri.queryParameters.isEmpty ? null : tripUri.queryParameters,
      );
    }

    return tripUri;
  }

  Future<void> tripSendLoadedOnce() async {
    if (tripLoadedOnceSent) {
      debugPrint('Wheel Loaded already sent, skip');
      return;
    }

    final int tripNow = DateTime.now().millisecondsSinceEpoch;

    await tripPostStat(
      event: 'Loaded',
      timeStart: tripStartLoadTimestamp,
      timeFinish: tripNow,
      url: tripCurrentUrl,
      appSid: tripSpy.tripAppsFlyerUid,
      firstPageTs: tripFirstPageTimestamp,
    );

    tripLoadedOnceSent = true;
  }
}