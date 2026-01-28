import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

// ВАЖНО: если у тебя уже есть файл с пальмой‑лоадером, можешь вынести
// TripPalmLoader / _TripPalmLeaf / _TripFallingCircle в отдельный loader.dart
// и импортировать оттуда. Здесь – полный рабочий код в одном файле.

class TripFishCalendarHelpLite extends StatefulWidget {
  const TripFishCalendarHelpLite({super.key});

  @override
  State<TripFishCalendarHelpLite> createState() =>
      _TripFishCalendarHelpLiteState();
}

class _TripFishCalendarHelpLiteState extends State<TripFishCalendarHelpLite> {
  InAppWebViewController? tripFishCalendarWebViewController;
  bool tripFishCalendarLoading = true;

  Future<bool> tripFishCalendarGoBackInWebViewIfPossible() async {
    if (tripFishCalendarWebViewController == null) return false;
    try {
      final bool tripFishCalendarCanBack =
      await tripFishCalendarWebViewController!.canGoBack();
      if (tripFishCalendarCanBack) {
        await tripFishCalendarWebViewController!.goBack();
        return true;
      }
    } catch (_) {}
    return false;
  }

  @override
  Widget build(BuildContext tripFishCalendarContext) {
    return WillPopScope(
      onWillPop: () async {
        final bool tripFishCalendarHandled =
        await tripFishCalendarGoBackInWebViewIfPossible();
        return tripFishCalendarHandled ? false : false;
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          title: const Text(""),
          centerTitle: true,
          backgroundColor: Colors.black,
          elevation: 0,
        ),
        body: Stack(
          children: <Widget>[
            InAppWebView(
              initialFile: 'assets/trip.html',
              initialSettings: InAppWebViewSettings(
                javaScriptEnabled: true,
                supportZoom: false,
                disableHorizontalScroll: false,
                disableVerticalScroll: false,
                transparentBackground: true,
                mediaPlaybackRequiresUserGesture: false,
                disableDefaultErrorPage: true,
                allowsInlineMediaPlayback: true,
                allowsPictureInPictureMediaPlayback: true,
                useOnDownloadStart: true,
                javaScriptCanOpenWindowsAutomatically: true,
              ),
              onWebViewCreated:
                  (InAppWebViewController tripFishCalendarController) {
                tripFishCalendarWebViewController =
                    tripFishCalendarController;
              },
              onLoadStart: (
                  InAppWebViewController tripFishCalendarController,
                  Uri? tripFishCalendarUrl,
                  ) =>
                  setState(() => tripFishCalendarLoading = true),
              onLoadStop: (
                  InAppWebViewController tripFishCalendarController,
                  Uri? tripFishCalendarUrl,
                  ) async =>
                  setState(() => tripFishCalendarLoading = false),
              onLoadError: (
                  InAppWebViewController tripFishCalendarController,
                  Uri? tripFishCalendarUrl,
                  int tripFishCalendarCode,
                  String tripFishCalendarMessage,
                  ) =>
                  setState(() => tripFishCalendarLoading = false),
            ),

            // Пальма цвета тиффани по середине экрана, с которой падают кружки
            if (tripFishCalendarLoading)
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
}

// ============================================================================
// TripPalmLoader – пальма цвета тифани по центру с падающими кружками
// ============================================================================

class TripPalmLoader extends StatefulWidget {
  const TripPalmLoader({super.key});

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
      backgroundColor: Colors.transparent,
      body: Container(
        color: tripBackground.withOpacity(0.0),
        child: Center(
          child: AnimatedBuilder(
            animation: tripPalmController,
            builder: (BuildContext context, Widget? child) {
              final double tripSwingValue =
                  math.sin(tripSwingAnimation.value * 2 * math.pi) * 0.18;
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
                      top: 120 + 60 * ((tripFallValue + 0.35) % 1.0),
                      right: 80 + 10 * math.cos(tripFallValue * 2 * math.pi),
                      child: _TripFallingCircle(
                        tripRadius: 4,
                        tripColor: tripTiffany.withOpacity(0.7),
                      ),
                    ),
                    Positioned(
                      top: 120 + 70 * ((tripFallValue + 0.7) % 1.0),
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
                                tripAngle: -0.7,
                                tripColor: tripTiffany,
                              ),
                              _TripPalmLeaf(
                                tripAngle: -0.25,
                                tripColor: tripTiffany,
                              ),
                              _TripPalmLeaf(
                                tripAngle: 0.25,
                                tripColor: tripTiffany,
                              ),
                              _TripPalmLeaf(
                                tripAngle: 0.7,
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
                                  tripTiffany.withOpacity(0.95),
                                  tripTiffany.withOpacity(0.3),
                                ],
                              ),
                              boxShadow: <BoxShadow>[
                                BoxShadow(
                                  color: tripTiffany.withOpacity(0.5),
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
                              color: Colors.white.withOpacity(0.08),
                              boxShadow: <BoxShadow>[
                                BoxShadow(
                                  color: tripTiffany.withOpacity(0.3),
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
              tripColor.withOpacity(0.25),
              tripColor,
            ],
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: tripColor.withOpacity(0.45),
              blurRadius: 15,
              spreadRadius: 1,
            ),
          ],
        ),
      ),
    );
  }
}