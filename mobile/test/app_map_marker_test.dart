import 'package:apreensao_inteligente_mobile/widgets/app_map_marker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('AppMapMarker renders centered marker container', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AppMapMarker(),
        ),
      ),
    );

    expect(find.byType(AppMapMarker), findsOneWidget);
    expect(find.byType(Container), findsWidgets);
  });

  test('AppMapMarker static constants keep expected dimensions', () {
    expect(AppMapMarker.width, 30);
    expect(AppMapMarker.height, 30);
    expect(AppMapMarker.popupSpacing, 4);
    expect(AppMapMarker.popupYOffset(), -(AppMapMarker.height / 2 + AppMapMarker.popupSpacing));
  });
}
