import 'package:flutter/material.dart';

class AppMapMarker extends StatelessWidget {
  const AppMapMarker({super.key, this.color = const Color(0xFF2A81CB)});

  final Color color;

  // Marker box used by flutter_map for anchor math.
  static const double width = 20;
  static const double height = 20;
  static const double popupSpacing = 4;

  static double popupYOffset() {
    return -(height / 2 + popupSpacing);
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.4),
              blurRadius: 6,
              spreadRadius: 2,
            ),
          ],
        ),
      ),
    );
  }
}
