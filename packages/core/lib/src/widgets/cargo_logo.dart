import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// The isometric cube mark with an orange dot, on a rounded navy tile.
class LogoTile extends StatelessWidget {
  const LogoTile({super.key, this.size = 72, this.background = AppColors.navyLight});

  final double size;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(size * 0.24)),
      child: Stack(
        children: [
          Center(child: CubeMark(size: size * 0.58)),
          Positioned(
            right: size * 0.16,
            bottom: size * 0.16,
            child: Container(
              width: size * 0.13,
              height: size * 0.13,
              decoration: const BoxDecoration(color: AppColors.orange, shape: BoxShape.circle),
            ),
          ),
        ],
      ),
    );
  }
}

class CubeMark extends StatelessWidget {
  const CubeMark({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: size, height: size, child: CustomPaint(painter: _CubePainter()));
}

class _CubePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    Offset p(double x, double y) => Offset(x * s.width, y * s.height);
    final top = p(0.5, 0.06), rt = p(0.93, 0.29), rb = p(0.93, 0.73);
    final bottom = p(0.5, 0.96), lb = p(0.07, 0.73), lt = p(0.07, 0.29), c = p(0.5, 0.52);

    Path face(List<Offset> pts) => Path()..addPolygon(pts, true);

    canvas.drawPath(face([top, rt, c, lt]), Paint()..color = Colors.white);
    canvas.drawPath(face([lt, c, bottom, lb]), Paint()..color = const Color(0xFFE6E9EF));
    canvas.drawPath(face([c, rt, rb, bottom]), Paint()..color = const Color(0xFFFFC27A));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// "Cargo" + orange "Link".
class CargoLinkWordmark extends StatelessWidget {
  const CargoLinkWordmark({super.key, this.fontSize = 24, this.cargoColor = Colors.white});

  final double fontSize;
  final Color cargoColor;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontSize: fontSize, fontWeight: FontWeight.w700);
    return Text.rich(TextSpan(children: [
      TextSpan(text: 'Cargo', style: style.copyWith(color: cargoColor)),
      TextSpan(text: 'Link', style: style.copyWith(color: AppColors.orange)),
    ]));
  }
}
