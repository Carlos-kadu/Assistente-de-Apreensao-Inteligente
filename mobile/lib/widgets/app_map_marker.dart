import 'package:flutter/material.dart';

class AppMapMarker extends StatelessWidget {
  const AppMapMarker({super.key});

  // Marker box used by flutter_map for anchor math.
  static const double width = 30;
  static const double height = 44;
  static const double popupSpacing = 8;
  static const double _tipCalibrationY = 3;

  static double popupYOffset() {
    return -(height + popupSpacing);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          Positioned(
            bottom: 6,
            child: Container(
              width: 16,
              height: 6,
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.25),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const Positioned(
            bottom: _tipCalibrationY,
            child: Icon(
              Icons.location_on,
              size: 41,
              color: Color(0xFF2A81CB),
            ),
          ),
        ],
      ),
    );
  }
}
