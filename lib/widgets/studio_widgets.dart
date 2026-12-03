import 'dart:math' as math;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../core/rayvvin_theme.dart';

class RayvvinWordmark extends StatelessWidget {
  const RayvvinWordmark({
    super.key,
    this.light = true,
    this.height = 24,
  });

  final bool light;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      light
          ? 'assets/images/rayvvin_logo_light.png'
          : 'assets/images/rayvvin_logo_dark.png',
      height: height,
      fit: BoxFit.contain,
    );
  }
}

class HairlineCard extends StatelessWidget {
  const HairlineCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.accentTopColor,
    this.radius = 18,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? accentTopColor;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final lineColor = isDark
        ? RayvvinColors.darkLine
        : RayvvinColors.lightLine.withValues(alpha: 0.85);
    final bg = isDark ? RayvvinColors.darkSurface : RayvvinColors.lightSurface;

    final card = Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: lineColor, width: 1),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: RayvvinColors.pine.withValues(alpha: 0.045),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (accentTopColor != null)
            Container(height: 3, color: accentTopColor),
          Padding(padding: padding, child: child),
        ],
      ),
    );

    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: card,
      ),
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.status,
    this.customLabel,
    this.showDot = true,
  });

  final String status;
  final String? customLabel;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    final key = status.toLowerCase();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Color fg;
    Color bg;
    switch (key) {
      case 'published':
      case 'active':
      case 'open':
      case 'completed':
      case 'captured':
      case 'verified':
      case 'credit':
      case 'delivered':
        fg = isDark ? RayvvinColors.mintBright : RayvvinColors.sage;
        bg = RayvvinColors.teal.withValues(alpha: isDark ? 0.24 : 0.11);
        break;
      case 'shipped':
      case 'fulfilled':
      case 'processing':
      case 'chilled':
      case 'crypto':
        fg = isDark ? const Color(0xFF67E8F9) : RayvvinColors.sky;
        bg = RayvvinColors.sky.withValues(alpha: isDark ? 0.24 : 0.11);
        break;
      case 'frozen':
        fg = isDark ? const Color(0xFFA5B4FC) : const Color(0xFF4338CA);
        bg = const Color(0xFF4338CA).withValues(alpha: isDark ? 0.24 : 0.10);
        break;
      case 'not_fulfilled':
      case 'awaiting':
      case 'pending':
      case 'busy':
        fg = isDark ? const Color(0xFFFDBA74) : RayvvinColors.terracotta;
        bg = RayvvinColors.terracotta.withValues(alpha: isDark ? 0.24 : 0.11);
        break;
      case 'canceled':
      case 'cancelled':
      case 'failed':
      case 'debit':
      case 'rejected':
      case 'paused':
        fg = isDark ? const Color(0xFFFCA5A5) : RayvvinColors.danger;
        bg = RayvvinColors.danger.withValues(alpha: isDark ? 0.24 : 0.10);
        break;
      default:
        fg = isDark ? RayvvinColors.darkMutedInk : RayvvinColors.lightMutedInk;
        bg = fg.withValues(alpha: 0.12);
    }

    const labelMap = {
      'not_fulfilled': 'Needs Packing',
      'fulfilled': 'Packed',
      'shipped': 'Dispatched',
      'captured': 'Paid',
      'awaiting': 'Awaiting',
      'canceled': 'Cancelled',
      'published': 'Live',
    };

    final raw = customLabel ?? labelMap[key] ?? key.replaceAll('_', ' ');
    final text = raw.isEmpty ? 'Status' : raw[0].toUpperCase() + raw.substring(1);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 5.5,
              height: 5.5,
              decoration: BoxDecoration(
                color: fg,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: fg,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}

class SafeProduceImage extends StatelessWidget {
  const SafeProduceImage({
    super.key,
    required this.url,
    this.width = 56,
    this.height = 56,
    this.radius = 12,
  });

  final String? url;
  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final placeholder = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: isDark ? RayvvinColors.darkSubtle : RayvvinColors.lightSubtle,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(
        Icons.shopping_basket_outlined,
        size: math.min(width, height) * 0.42,
        color: isDark ? RayvvinColors.darkMutedInk : RayvvinColors.lightMutedInk,
      ),
    );

    if (url == null || url!.trim().isEmpty) return placeholder;

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: CachedNetworkImage(
        imageUrl: url!.trim(),
        width: width,
        height: height,
        fit: BoxFit.cover,
        placeholder: (_, __) => placeholder,
        errorWidget: (_, __, ___) => placeholder,
      ),
    );
  }
}

class MerchantQuickAction extends StatelessWidget {
  const MerchantQuickAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.accentColor,
    this.badgeCount = 0,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? accentColor;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = accentColor ?? (isDark ? RayvvinColors.mintBright : RayvvinColors.pine);
    final tileBg = isDark
        ? RayvvinColors.darkSurface
        : RayvvinColors.lightSurface;
    final iconBg = accentColor != null
        ? accentColor!.withValues(alpha: isDark ? 0.22 : 0.12)
        : (isDark ? RayvvinColors.darkSubtle : RayvvinColors.mint);

    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            decoration: BoxDecoration(
              color: tileBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isDark
                    ? RayvvinColors.darkLine
                    : RayvvinColors.lightLine.withValues(alpha: 0.85),
              ),
              boxShadow: isDark
                  ? null
                  : [
                      BoxShadow(
                        color: RayvvinColors.pine.withValues(alpha: 0.04),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: iconBg,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(icon, size: 20, color: fg),
                    ),
                    if (badgeCount > 0)
                      Positioned(
                        top: -5,
                        right: -6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 2),
                          decoration: BoxDecoration(
                            color: RayvvinColors.terracotta,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: tileBg, width: 1.5),
                          ),
                          child: Text(
                            '$badgeCount',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SectionHeading extends StatelessWidget {
  const SectionHeading({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).brightness == Brightness.dark
        ? RayvvinColors.darkMutedInk
        : RayvvinColors.lightMutedInk;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    subtitle!,
                    style: TextStyle(fontSize: 12.5, color: muted),
                  ),
                ),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class EmptyStateCard extends StatelessWidget {
  const EmptyStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.action,
  });

  final IconData icon;
  final String title;
  final String description;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? RayvvinColors.darkMutedInk : RayvvinColors.lightMutedInk;
    return HairlineCard(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
      child: Column(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: isDark ? RayvvinColors.darkSubtle : RayvvinColors.mint,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              icon,
              size: 26,
              color: isDark ? RayvvinColors.mintBright : RayvvinColors.teal,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: muted, height: 1.45),
          ),
          if (action != null) ...[
            const SizedBox(height: 18),
            action!,
          ],
        ],
      ),
    );
  }
}

/// Custom-painted GBP Revenue Trajectory Area Chart.
class GbpRevenueChart extends StatelessWidget {
  const GbpRevenueChart({
    super.key,
    required this.points,
    required this.labels,
  });

  final List<double> points;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (points.isEmpty) {
      return Container(
        height: 140,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isDark ? RayvvinColors.darkCanvas : RayvvinColors.lightCanvas,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          'No GBP sales in this period yet',
          style: TextStyle(
            fontSize: 12.5,
            color: isDark ? RayvvinColors.darkMutedInk : RayvvinColors.lightMutedInk,
          ),
        ),
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 148,
          width: double.infinity,
          child: CustomPaint(
            painter: _GbpAreaPainter(
              points: points,
              strokeColor: isDark ? RayvvinColors.mintBright : RayvvinColors.teal,
              gridColor: isDark
                  ? RayvvinColors.darkLine
                  : RayvvinColors.lightLine.withValues(alpha: 0.75),
              textColor: isDark ? RayvvinColors.darkMutedInk : RayvvinColors.lightMutedInk,
            ),
          ),
        ),
        if (labels.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                labels.first,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? RayvvinColors.darkMutedInk
                      : RayvvinColors.lightMutedInk,
                ),
              ),
              if (labels.length > 2)
                Text(
                  labels[labels.length ~/ 2],
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? RayvvinColors.darkMutedInk
                        : RayvvinColors.lightMutedInk,
                  ),
                ),
              if (labels.length > 1)
                Text(
                  labels.last,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? RayvvinColors.darkMutedInk
                        : RayvvinColors.lightMutedInk,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _GbpAreaPainter extends CustomPainter {
  _GbpAreaPainter({
    required this.points,
    required this.strokeColor,
    required this.gridColor,
    required this.textColor,
  });

  final List<double> points;
  final Color strokeColor;
  final Color gridColor;
  final Color textColor;

  @override
  void paint(Canvas canvas, Size size) {
    final maxVal = points.reduce(math.max);
    final safeMax = maxVal <= 0 ? 10.0 : maxVal * 1.15;
    const leftPad = 44.0;
    const topPad = 10.0;
    const bottomPad = 6.0;
    final chartW = math.max(10.0, size.width - leftPad - 6);
    final chartH = math.max(10.0, size.height - topPad - bottomPad);

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;

    for (int i = 0; i <= 2; i++) {
      final y = topPad + (chartH / 2) * i;
      canvas.drawLine(Offset(leftPad, y), Offset(size.width, y), gridPaint);
      final val = safeMax * (1 - i / 2);
      final tp = TextPainter(
        text: TextSpan(
          text: '£${val >= 100 ? val.toStringAsFixed(0) : val.toStringAsFixed(1)}',
          style: TextStyle(fontSize: 10, color: textColor, fontWeight: FontWeight.w500),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }

    final coords = <Offset>[];
    for (int i = 0; i < points.length; i++) {
      final x = points.length == 1
          ? leftPad + chartW / 2
          : leftPad + (chartW * i / (points.length - 1));
      final y = topPad + chartH * (1 - (points[i] / safeMax).clamp(0.0, 1.0));
      coords.add(Offset(x, y));
    }

    final linePath = Path()..moveTo(coords.first.dx, coords.first.dy);
    for (int i = 1; i < coords.length; i++) {
      final prev = coords[i - 1];
      final curr = coords[i];
      final midX = (prev.dx + curr.dx) / 2;
      linePath.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
    }

    final fillPath = Path.from(linePath)
      ..lineTo(coords.last.dx, topPad + chartH)
      ..lineTo(coords.first.dx, topPad + chartH)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          strokeColor.withValues(alpha: 0.28),
          strokeColor.withValues(alpha: 0.01),
        ],
      ).createShader(Rect.fromLTWH(leftPad, topPad, chartW, chartH));

    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(linePath, strokePaint);

    final dotPaint = Paint()..color = strokeColor;
    final haloPaint = Paint()..color = strokeColor.withValues(alpha: 0.2);
    for (final c in coords) {
      final r = points.length > 16 ? 2.4 : 3.6;
      canvas.drawCircle(c, r + 2.5, haloPaint);
      canvas.drawCircle(c, r, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _GbpAreaPainter oldDelegate) =>
      oldDelegate.points != points || oldDelegate.strokeColor != strokeColor;
}
