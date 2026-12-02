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
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? accentTopColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final lineColor = isDark ? RayvvinColors.darkLine : RayvvinColors.lightLine;
    final bg = isDark ? RayvvinColors.darkSurface : RayvvinColors.lightSurface;

    final card = Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: lineColor),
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: card,
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.status,
    this.customLabel,
  });

  final String status;
  final String? customLabel;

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
        bg = RayvvinColors.teal.withValues(alpha: isDark ? 0.24 : 0.12);
        break;
      case 'shipped':
      case 'fulfilled':
      case 'processing':
      case 'chilled':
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
        fg = isDark ? const Color(0xFFFDBA74) : RayvvinColors.saffron;
        bg = RayvvinColors.saffron.withValues(alpha: isDark ? 0.22 : 0.12);
        break;
      case 'canceled':
      case 'cancelled':
      case 'failed':
      case 'debit':
      case 'rejected':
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
    };

    final text = customLabel ?? labelMap[key] ?? key.replaceAll('_', ' ');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: fg.withValues(alpha: 0.28)),
      ),
      child: Text(
        text[0].toUpperCase() + text.substring(1),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: fg,
          letterSpacing: 0.1,
        ),
      ),
    );
  }
}

class SafeProduceImage extends StatelessWidget {
  const SafeProduceImage({
    super.key,
    required this.url,
    this.width = 52,
    this.height = 52,
    this.radius = 10,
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
        border: Border.all(
          color: isDark ? RayvvinColors.darkLine : RayvvinColors.lightLine,
        ),
      ),
      child: Icon(
        Icons.inventory_2_outlined,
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
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    subtitle!,
                    style: TextStyle(fontSize: 12, color: muted),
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
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: isDark ? RayvvinColors.darkSubtle : RayvvinColors.mint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: isDark ? RayvvinColors.mintBright : RayvvinColors.teal,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: muted, height: 1.45),
          ),
          if (action != null) ...[
            const SizedBox(height: 16),
            action!,
          ],
        ],
      ),
    );
  }
}

/// Custom-painted GBP Revenue Trajectory Area Chart (zero third-party chart fragility).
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
        height: 145,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isDark ? RayvvinColors.darkCanvas : RayvvinColors.lightCanvas,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isDark ? RayvvinColors.darkLine : RayvvinColors.lightLine,
          ),
        ),
        child: Text(
          'No GBP sales in this period yet',
          style: TextStyle(
            fontSize: 12,
            color: isDark ? RayvvinColors.darkMutedInk : RayvvinColors.lightMutedInk,
          ),
        ),
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 150,
          width: double.infinity,
          child: CustomPaint(
            painter: _GbpAreaPainter(
              points: points,
              strokeColor: isDark ? RayvvinColors.mintBright : RayvvinColors.teal,
              gridColor: isDark ? RayvvinColors.darkLine : RayvvinColors.lightLine,
              textColor: isDark ? RayvvinColors.darkMutedInk : RayvvinColors.lightMutedInk,
            ),
          ),
        ),
        if (labels.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                labels.first,
                style: TextStyle(
                  fontSize: 10.5,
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
    const leftPad = 42.0;
    const topPad = 10.0;
    const bottomPad = 6.0;
    final chartW = math.max(10.0, size.width - leftPad - 6);
    final chartH = math.max(10.0, size.height - topPad - bottomPad);

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;

    // 3 horizontal GBP gridlines
    for (int i = 0; i <= 2; i++) {
      final y = topPad + (chartH / 2) * i;
      canvas.drawLine(Offset(leftPad, y), Offset(size.width, y), gridPaint);
      final val = safeMax * (1 - i / 2);
      final tp = TextPainter(
        text: TextSpan(
          text: '£${val >= 100 ? val.toStringAsFixed(0) : val.toStringAsFixed(1)}',
          style: TextStyle(fontSize: 10, color: textColor),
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
          strokeColor.withValues(alpha: 0.02),
        ],
      ).createShader(Rect.fromLTWH(leftPad, topPad, chartW, chartH));

    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(linePath, strokePaint);

    // Data point dots
    final dotPaint = Paint()..color = strokeColor;
    for (final c in coords) {
      canvas.drawCircle(c, points.length > 16 ? 2.2 : 3.4, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _GbpAreaPainter oldDelegate) =>
      oldDelegate.points != points || oldDelegate.strokeColor != strokeColor;
}
