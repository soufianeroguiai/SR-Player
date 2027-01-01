import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../l10n/app_localizations.dart';
import '../models/subtitle_settings.dart';
import '../services/subtitles.dart';

// ───────── subtitle style builder ─────────

TextStyle buildSubtitleTextStyle(SubtitleSettings s) {
  final shadows = <Shadow>[];

  if (s.outlineWidth > 0) {
    final effectiveOutline = s.outlineWidth * s.outlineScale;
    const steps = 16;
    for (var i = 0; i < steps; i++) {
      final angle = (2 * math.pi / steps) * i;
      shadows.add(Shadow(
        color: s.outlineColor,
        offset: Offset(
          math.cos(angle) * effectiveOutline,
          math.sin(angle) * effectiveOutline,
        ),
        blurRadius: s.improveAntiAliasing ? 0.5 : 0.0,
      ));
    }
  }

  if (s.shadowEnabled) {
    shadows.add(Shadow(
      color: s.shadowColor.withValues(alpha: s.shadowOpacity),
      offset: Offset(s.shadowOffsetX, s.shadowOffsetY),
      blurRadius: s.shadowBlurRadius,
    ));
  }

  final effectiveFontSize = s.fontSize * s.subtitleScale;
  final effectiveHeight = s.lineHeight + (s.lineSpacing - 1.0);

  final baseStyle = TextStyle(
    fontSize: effectiveFontSize,
    color: s.textColor.withValues(alpha: s.textOpacity),
    fontWeight: _fontWeight(s.fontWeightIndex),
    fontStyle: s.italic ? FontStyle.italic : FontStyle.normal,
    // "معالجة النصوص المعقدة" مفعّلة = كل ميزات الخط (الوصلات والبدائل
    // السياقية)؛ معطّلة = رسم مبسّط بلا وصلات.
    fontFeatures: s.complexTextRendering
        ? null
        : const [
            FontFeature.disable('liga'),
            FontFeature.disable('clig'),
            FontFeature.disable('calt'),
          ],
    letterSpacing: s.letterSpacing,
    wordSpacing: s.wordSpacing,
    height: effectiveHeight > 0 ? effectiveHeight : null,
    backgroundColor: s.bgOpacity > 0 ? s.bgColor.withValues(alpha: s.bgOpacity) : null,
    shadows: shadows.isEmpty ? null : shadows,
  );

  if (_isBuiltInFont(s.fontFamily)) {
    return baseStyle.copyWith(fontFamily: s.fontFamily == 'Roboto' ? null : s.fontFamily);
  }

  try {
    return GoogleFonts.getFont(s.fontFamily, textStyle: baseStyle);
  } catch (_) {
    return baseStyle;
  }
}

TextAlign buildSubtitleTextAlign(SubtitleSettings s) {
  switch (s.alignment) {
    case SubtitleAlignment.right:
      return TextAlign.right;
    case SubtitleAlignment.left:
      return TextAlign.left;
    case SubtitleAlignment.center:
    default:
      return TextAlign.center;
  }
}

EdgeInsets buildSubtitlePadding(SubtitleSettings s) {
  double top = s.verticalMargin;
  double bottom = s.bottomMargin;

  bottom += s.safeAreaPadding;
  top += s.safeAreaPadding;

  if (s.position == SubtitlePosition.top) {
    bottom = 0;
  } else if (s.position == SubtitlePosition.center) {
    top = 0;
    bottom = 0;
  } else {
    top = 0;
  }

  return EdgeInsets.only(
    left: s.horizontalMargin,
    right: s.horizontalMargin,
    top: top,
    bottom: bottom,
  );
}

int? getMaxLines(SubtitleSettings s) {
  if (!s.autoWrap) return 1;
  return s.maxLines;
}

bool _isBuiltInFont(String font) {
  const builtIn = {'Roboto', 'monospace', 'sans-serif'};
  return builtIn.contains(font);
}

FontWeight _fontWeight(int index) {
  switch (index) {
    case 0: return FontWeight.w300;
    case 1: return FontWeight.normal;
    case 2: return FontWeight.w600;
    case 3: return FontWeight.w800;
    default: return FontWeight.normal;
  }
}

// ───────── subtitle renderer ─────────

final RegExp _arabicRegExp =
    RegExp(r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]');
final RegExp _rtlRegExp = RegExp(r'[\u0590-\u08FF\uFB1D-\uFDFF\uFE70-\uFEFF]');
final RegExp _ltrRegExp =
    RegExp(r'[A-Za-z\u00C0-\u024F\u0370-\u03FF\u0400-\u04FF]');

bool? _firstStrongIsRtl(String text) {
  if (_arabicRegExp.hasMatch(text)) {
    for (final rune in text.runes) {
      final ch = String.fromCharCode(rune);
      if (_rtlRegExp.hasMatch(ch)) return true;
      if (_ltrRegExp.hasMatch(ch)) return false;
    }
    return true;
  }
  for (final rune in text.runes) {
    final ch = String.fromCharCode(rune);
    if (_rtlRegExp.hasMatch(ch)) return true;
    if (_ltrRegExp.hasMatch(ch)) return false;
  }
  return null;
}

String _fixLeadingPunctuation(String text) {
  return text.split('\n').map((line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return line;
    final match =
        RegExp(r'^([\.?!,;،؛…]+)\s*(.+)$').firstMatch(trimmed);
    if (match != null) {
      final punct = match.group(1)!;
      final body = match.group(2)!;
      if (_arabicRegExp.hasMatch(body)) {
        return '$body$punct';
      }
    }
    return line;
  }).join('\n');
}

String _fixBidiLines(String text) {
  const rlm = '\u200F';
  return text.split('\n').map((line) {
    if (line.trim().isEmpty) return line;
    final clean = line.replaceAll(rlm, '');
    return _firstStrongIsRtl(clean) == true ? '$rlm$clean$rlm' : clean;
  }).join('\n');
}

class SubtitleRenderer extends StatefulWidget {
  final SubtitleEntry? currentEntry;
  final SubtitleSettings settings;
  final Rect videoRect;
  final Size videoSize;
  final Size screenSize;
  final EdgeInsets safeArea;
  final bool visible;

  /// Lets the player hit-test gestures against the line on screen.
  final Key? boundsKey;

  const SubtitleRenderer({
    super.key,
    required this.currentEntry,
    required this.settings,
    required this.videoRect,
    required this.videoSize,
    required this.screenSize,
    required this.safeArea,
    this.visible = true,
    this.boundsKey,
  });

  @override
  State<SubtitleRenderer> createState() => _SubtitleRendererState();
}

class _SubtitleRendererState extends State<SubtitleRenderer> {
  late SubtitleSettings _cachedSettings;
  late TextStyle _cachedTextStyle;

  @override
  void initState() {
    super.initState();
    _cachedSettings = widget.settings;
    _cachedTextStyle = buildSubtitleTextStyle(_cachedSettings);
  }

  @override
  void didUpdateWidget(covariant SubtitleRenderer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings != widget.settings) {
      _cachedSettings = widget.settings;
      _cachedTextStyle = buildSubtitleTextStyle(_cachedSettings);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rawText = widget.currentEntry?.text ?? '';
    final displayText = _fixLeadingPunctuation(rawText);

    if (!widget.visible || !widget.settings.autoShow || displayText.isEmpty) {
      return const SizedBox.shrink();
    }

    final layout = SubtitleLayoutEngine.calculate(
      settings: widget.settings,
      videoSize: widget.videoSize,
      videoRect: widget.videoRect,
      screenSize: widget.screenSize,
      safeArea: widget.safeArea,
    );

    final textStyle = _cachedTextStyle.copyWith(fontSize: layout.fontSize);

    final isRtl = _firstStrongIsRtl(displayText);
    final TextDirection textDir = isRtl == null
        ? Directionality.of(context)
        : (isRtl ? TextDirection.rtl : TextDirection.ltr);

    final textSpan = TextSpan(
      text: _fixBidiLines(displayText),
      style: textStyle,
    );

    Widget textWidget = Directionality(
      textDirection: textDir,
      child: RichText(
        text: textSpan,
        textAlign: layout.textAlign,
        maxLines: widget.settings.autoWrap ? widget.settings.maxLines : 1,
        overflow: TextOverflow.ellipsis,
        textWidthBasis: TextWidthBasis.longestLine,
      ),
    );

    if (widget.settings.bgOpacity > 0) {
      double radius;
      switch (widget.settings.bgShape) {
        case SubtitleBgShape.rectangle:
          radius = 0;
          break;
        case SubtitleBgShape.capsule:
          radius = 100;
          break;
        case SubtitleBgShape.rounded:
        default:
          radius = widget.settings.bgBorderRadius;
      }
      textWidget = Container(
        padding: EdgeInsets.all(widget.settings.bgPadding),
        decoration: BoxDecoration(
          color: widget.settings.bgColor
              .withValues(alpha: widget.settings.bgOpacity),
          borderRadius: BorderRadius.circular(radius),
          border: widget.settings.bgBorderWidth > 0
              ? Border.all(
                  color: widget.settings.bgBorderColor,
                  width: widget.settings.bgBorderWidth)
              : null,
        ),
        child: textWidget,
      );
    }

    return Positioned(
      left: widget.videoRect.left,
      top: widget.videoRect.top,
      width: widget.videoRect.width,
      height: widget.videoRect.height,
      child: ClipRect(
        child: Align(
          alignment: layout.alignment,
          child: Padding(
            padding: layout.padding,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: layout.maxWidth),
              child: RepaintBoundary(
                key: widget.boundsKey,
                child: widget.settings.improveAnimation
                    ? AnimatedSwitcher(
                        duration: const Duration(milliseconds: 160),
                        child: KeyedSubtree(
                          key: ValueKey(displayText),
                          child: textWidget,
                        ),
                      )
                    : textWidget,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────── subtitle preview ─────────

class SubtitlePreview extends StatelessWidget {
  final SubtitleSettings settings;
  final String? text;

  const SubtitlePreview({
    super.key,
    required this.settings,
    this.text,
  });

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final displayText = text ?? t.subtitlePreviewText;
    final textStyle = buildSubtitleTextStyle(settings);
    final textAlign = buildSubtitleTextAlign(settings);

    Widget textWidget = Text(
      displayText,
      style: textStyle,
      textAlign: textAlign,
      maxLines: settings.autoWrap ? settings.maxLines : 1,
      overflow: TextOverflow.ellipsis,
    );

    if (settings.bgOpacity > 0) {
      double radius;
      switch (settings.bgShape) {
        case SubtitleBgShape.rectangle:
          radius = 0;
          break;
        case SubtitleBgShape.capsule:
          radius = 100;
          break;
        case SubtitleBgShape.rounded:
        default:
          radius = settings.bgBorderRadius;
      }

      textWidget = Container(
        padding: EdgeInsets.all(settings.bgPadding),
        decoration: BoxDecoration(
          color: settings.bgColor.withOpacity(settings.bgOpacity),
          borderRadius: BorderRadius.circular(radius),
          border: settings.bgBorderWidth > 0
              ? Border.all(color: settings.bgBorderColor, width: settings.bgBorderWidth)
              : null,
        ),
        child: textWidget,
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.6),
      ),
      child: Center(child: textWidget),
    );
  }
}
