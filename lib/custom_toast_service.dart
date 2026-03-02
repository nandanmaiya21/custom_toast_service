import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

enum CustomToastType { error, info, success, alert }

Map<CustomToastType, Color> customToastColor = {
  CustomToastType.error: const Color.fromRGBO(250, 205, 206, 1),
  CustomToastType.info: const Color.fromRGBO(255, 255, 255, 1),
  CustomToastType.success: const Color.fromRGBO(222, 250, 224, 1),
  CustomToastType.alert: const Color.fromRGBO(250, 237, 187, 1),
};

Map<CustomToastType, Color> customToastBorderColor = {
  CustomToastType.error: Colors.red,
  CustomToastType.info: Colors.black,
  CustomToastType.success: Colors.green.shade700,
  CustomToastType.alert: const Color.fromRGBO(245, 196, 0, 1),
};

Map<CustomToastType, Color> customToastTextColor = {
  CustomToastType.error: Colors.red,
  CustomToastType.info: Colors.black,
  CustomToastType.success: Colors.green.shade700,
  CustomToastType.alert: const Color.fromRGBO(245, 196, 0, 1),
};

/// Where to place the logo relative to the text
enum LogoAlignment { left, right }

enum ToastPosition { top, bottom }

class _ToastRequest {
  final BuildContext context;
  final String message;
  final Duration duration;
  final CustomToastType toastType;
  final Widget? logo;
  final LogoAlignment logoAlignment;
  final double logoSize;
  Function()? onUserDismissed;
  final ToastPosition position;

  _ToastRequest({
    required this.context,
    required this.message,
    required this.duration,
    required this.toastType,
    this.logo,
    required this.logoAlignment,
    required this.logoSize,
    required this.position,
    this.onUserDismissed,
  });
}

class ToastService {
  ToastService._(); // private ctor to avoid instantiation

  static final List<_ToastRequest> _queue = [];
  static bool _isShowing = false;
  static OverlayEntry? _currentOverlayEntry;

  /// Enqueue and ensure processing
  static void show({
    required BuildContext context,
    required String message,
    Duration duration = const Duration(seconds: 4),
    CustomToastType toastType = CustomToastType.error,
    Widget? logo,
    LogoAlignment logoAlignment = LogoAlignment.left,
    double logoSize = 20.0,
    Function()? onDismissed,
    ToastPosition position = ToastPosition.bottom,
  }) {
    _queue.add(
      _ToastRequest(
        context: context,
        message: message,
        duration: duration,
        toastType: toastType,
        logo: logo,
        logoAlignment: logoAlignment,
        logoSize: logoSize,
        onUserDismissed: onDismissed,
        position: position,
      ),
    );

    // start processing if not already doing so
    if (!_isShowing) {
      _showNext();
    }
  }

  /// show the next toast in queue
  static void _showNext() {
    if (_queue.isEmpty) {
      _isShowing = false;
      return;
    }

    final req = _queue.removeAt(0);
    final overlay = Overlay.of(req.context);

    _isShowing = true;

    // create overlay entry and provide onDismissed callback that also notifies service
    late OverlayEntry overlayEntry;
    overlayEntry = OverlayEntry(
      builder: (context) => _ToastWidget(
        message: req.message,
        duration: req.duration,
        toastType: req.toastType,
        logo: req.logo,
        logoAlignment: req.logoAlignment,
        logoSize: req.logoSize,
        position: req.position,
        onDismissed: () {
          // remove overlay and show next
          try {
            overlayEntry.remove();
          } catch (_) {}
          _currentOverlayEntry = null;
          _isShowing = false;
          // show next in queue
          scheduleMicrotask(_showNext);
          req.onUserDismissed?.call();
        },
      ),
    );

    _currentOverlayEntry = overlayEntry;
    overlay.insert(overlayEntry);
  }

  /// Optional: clear pending queue and hide current toast
  static void clearAll() {
    _queue.clear();
    if (_currentOverlayEntry != null) {
      try {
        _currentOverlayEntry!.remove();
      } catch (_) {}
      _currentOverlayEntry = null;
      _isShowing = false;
    }
  }
}

void showToast(
  BuildContext context,
  String message, {
  Duration duration = const Duration(seconds: 4),
  CustomToastType toastType = CustomToastType.error,
  Widget? logo,
  LogoAlignment logoAlignment = LogoAlignment.left,
  double logoSize = 20.0,
  Function()? onDismissed,

  ToastPosition position = ToastPosition.bottom,
}) {
  ToastService.show(
    context: context,
    message: message,
    duration: duration,
    toastType: toastType,
    logo: logo,
    logoAlignment: logoAlignment,
    logoSize: logoSize,
    position: position,
    onDismissed: onDismissed,
  );
}

class _ToastWidget extends StatefulWidget {
  final String message;
  final Duration duration;
  final CustomToastType? toastType;
  final VoidCallback onDismissed;

  // Logo-related
  final Widget? logo;
  final LogoAlignment logoAlignment;
  final double logoSize;

  final ToastPosition position;

  const _ToastWidget({
    required this.message,
    required this.duration,
    required this.onDismissed,
    this.toastType,
    this.logo,
    this.logoAlignment = LogoAlignment.left,
    this.logoSize = 20.0,
    this.position = ToastPosition.bottom,
  });

  @override
  State<_ToastWidget> createState() => _ToastWidgetState();
}

class _ToastWidgetState extends State<_ToastWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _widthAnim;
  late Animation<double> _heightAnim;
  late Animation<double> _radiusAnim;
  late Animation<double> _textOpacityAnim;

  // Measured final height of the toast (text height + padding + possible logo area)
  double? _targetHeight;

  // constants
  static const double circleSize = 36.0;
  static const double horizontalMargin = 24.0;
  static const double finalPadH = 16.0;
  static const double finalPadV = 12.0;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
      reverseDuration: const Duration(milliseconds: 350),
    );

    // Width first
    _widthAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.5, curve: Curves.easeOutCubic),
    );

    // Height/padding later
    _heightAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.3, 0.8, curve: Curves.easeOutBack),
    );

    _radiusAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.7, curve: Curves.easeOut),
    );

    _textOpacityAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.6, 1.0, curve: Curves.easeIn),
      reverseCurve: const Interval(0.0, 0.4, curve: Curves.easeOut),
    );

    // Measure text AFTER the first frame (so MediaQuery is available).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _measureTargetHeightAndStart();
    });
  }

  Future<void> _measureTargetHeightAndStart() async {
    final maxWidth = MediaQuery.of(context).size.width;
    final double expandedWidth = maxWidth - horizontalMargin * 2;

    // Compute available text width depending on logo & alignment
    double textMaxWidth = expandedWidth - finalPadH * 2 - 4; // base

    if (widget.logo != null) {
      textMaxWidth -= widget.logoSize;
    }

    // Text style used both for layout measurement and actual rendering
    const textStyle = TextStyle(color: Colors.white, fontSize: 15, height: 1.2);

    final tp = TextPainter(
      text: TextSpan(text: widget.message, style: textStyle),
      textDirection: ui.TextDirection.ltr,
      maxLines: 10,
      textAlign: TextAlign.center,
    );

    // layout the text to measure its height
    tp.layout(minWidth: 0, maxWidth: textMaxWidth.clamp(0.0, expandedWidth));

    final double textHeight = tp.size.height;

    // base target height from text + vertical padding
    // Determine tallest content (text or logo)
    double contentHeight = textHeight;

    if (widget.logo != null) {
      contentHeight = math.max(contentHeight, widget.logoSize);
    }

    // Add vertical padding
    double target = contentHeight + finalPadV * 2;

    // If logo is present and alignment is top or center, add logo height + spacing
    // if (widget.logo != null &&
    //     (widget.logoAlignment == LogoAlignment.top ||
    //         widget.logoAlignment == LogoAlignment.center)) {
    //   target += widget.logoSize + widget.logoSpacing;
    // }

    // Ensure at least circle size
    _targetHeight = target < circleSize ? circleSize : target;

    if (!mounted) return;

    setState(() {}); // so build uses _targetHeight

    // Start animation and schedule auto-dismiss after animation completes
    await _controller.forward();
    if (!mounted) return;

    // Auto dismiss using widget.duration after fully shown
    await Future.delayed(widget.duration);
    if (!mounted) return;
    await _controller.reverse();
    widget.onDismissed();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _buildLogoScaled(double scale) {
    // If logo provided, render it inside a sized box scaled to logoSize * scale.
    if (widget.logo == null) return const SizedBox.shrink();

    return SizedBox(
      width: widget.logoSize * scale,
      height: widget.logoSize * scale,
      child: FittedBox(fit: BoxFit.contain, child: widget.logo),
    );
  }

  /// Build computes currentHeight numerically (lerp from circleSize -> _targetHeight)
  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).viewPadding.bottom + 16.0;
    final maxWidth = MediaQuery.of(context).size.width;
    final double expandedWidth = maxWidth - horizontalMargin * 2;
    final topPadding = MediaQuery.of(context).viewPadding.top + 16.0;

    return Positioned(
      bottom: widget.position == ToastPosition.bottom
          ? bottomPadding + 20
          : null,
      left: 0,
      right: 0,
      top: widget.position == ToastPosition.top ? topPadding + 20 : null,
      child: IgnorePointer(
        ignoring: true,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final double widthT = _widthAnim.value;
            final double heightT = _heightAnim.value;

            // current width is animated first
            final double currentWidth = ui.lerpDouble(
              circleSize,
              expandedWidth,
              widthT,
            )!;

            // current radius
            final double currentRadius = ui.lerpDouble(
              circleSize / 2,
              16.0,
              _radiusAnim.value,
            )!;

            // padding animates later
            final double padH = ui.lerpDouble(0, finalPadH, heightT)!;
            final double padV = ui.lerpDouble(0, finalPadV, heightT)!;

            // compute height: if we measured targetHeight use numeric lerp; otherwise fallback to circleSize
            final double finalHeight = _targetHeight ?? circleSize;
            final double currentHeight = ui.lerpDouble(
              circleSize,
              finalHeight,
              heightT,
            )!;

            // text available width should account for logo if left/right
            double availableTextWidth = currentWidth - padH * 2 - 4;
            if (widget.logo != null) {
              availableTextWidth -= widget.logoSize;
            }
            availableTextWidth = availableTextWidth.clamp(0.0, expandedWidth);

            // logo scale for initial circle phase -> we scale down as width expands

            final textWidget = Opacity(
              opacity: _textOpacityAnim.value,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: availableTextWidth),
                child: Text(
                  widget.message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color:
                        customToastTextColor[widget.toastType] ?? Colors.white,
                    fontSize: 15,
                    height: 1.2,
                  ),
                  maxLines: 10,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            );

            final logoFinalWidget = Opacity(
              opacity: _textOpacityAnim.value,
              child: SizedBox(
                width: widget.logoSize,
                height: widget.logoSize,
                child: FittedBox(fit: BoxFit.fill, child: widget.logo),
              ),
            );

            final circleVisual = Opacity(
              opacity: 1.0 - _textOpacityAnim.value,
              child: Transform.scale(
                scale: ui.lerpDouble(1.0, 0.9, widthT)!,
                child: Container(
                  width: circleSize * 0.6,
                  height: circleSize * 0.6,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white24,
                  ),
                ),
              ),
            );

            // If user provided a logo, we won't show the plain circle but we still show the scaled logo in its place
            final earlyCenter = widget.logo != null
                ? _buildLogoScaled(0.75 + 0.25 * widthT)
                : circleVisual;

            return Center(
              child: Material(
                color: Colors.transparent,
                child: Container(
                  width: currentWidth,
                  height: currentHeight,
                  constraints: BoxConstraints(
                    minHeight: circleSize,
                    maxWidth: expandedWidth,
                  ),
                  decoration: BoxDecoration(
                    color: widget.toastType != null
                        ? customToastColor[widget.toastType!]
                        : Colors.black87,
                    borderRadius: BorderRadius.circular(currentRadius),
                    border: Border.all(
                      color: customToastBorderColor[widget.toastType!]!,
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black26.withAlpha(20),
                        blurRadius: 8.0 * (0.5 + 0.5 * widthT),
                        offset: Offset(0, 2.0 + 6.0 * widthT),
                      ),
                    ],
                  ),

                  padding: EdgeInsets.symmetric(horizontal: padH),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Early animation center element (logo or circle)
                      Opacity(
                        opacity: 1.0 - _textOpacityAnim.value,
                        child: earlyCenter,
                      ),
                      Opacity(
                        opacity: _textOpacityAnim.value,
                        child: Stack(
                          alignment: Alignment.center,
                          clipBehavior: Clip.none,
                          children: [
                            // LEFT LOGO
                            if (widget.logo != null &&
                                widget.logoAlignment == LogoAlignment.left)
                              Positioned(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: logoFinalWidget,
                                ),
                              ),

                            // RIGHT LOGO
                            if (widget.logo != null &&
                                widget.logoAlignment == LogoAlignment.right)
                              Positioned(
                                child: Align(
                                  alignment: AlignmentGeometry.centerRight,
                                  child: logoFinalWidget,
                                ),
                              ),

                            // CENTERED TEXT
                            Padding(
                              padding: EdgeInsets.only(
                                top: widget.logoSize * 0.1,
                                left:
                                    widget.logo != null &&
                                        widget.logoAlignment ==
                                            LogoAlignment.left
                                    ? widget.logoSize
                                    : 0,
                                right:
                                    widget.logo != null &&
                                        widget.logoAlignment ==
                                            LogoAlignment.right
                                    ? widget.logoSize
                                    : 0,
                              ),
                              child: textWidget,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
