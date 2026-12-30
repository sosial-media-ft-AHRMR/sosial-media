import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sosial_media/widgets/location_picker_page.dart';

void main() {
  testWidgets(
    'LocationPickerPage mounts FlutterMap without unmodifiable map error',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: LocationPickerPage(
            initialLatitude: -6.2088,
            initialLongitude: 106.8456,
            initialLocationName: 'Jakarta, Indonesia',
          ),
        ),
      );

      await tester.pump();

      expect(find.byType(FlutterMap), findsOneWidget);
      expect(find.text('Pilih Lokasi'), findsOneWidget);
      expect(find.text('Jakarta, Indonesia'), findsOneWidget);
    },
  );

  testWidgets(
    'LocationViewerPage mounts FlutterMap without unmodifiable map error',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: LocationViewerPage(
            latitude: -6.2088,
            longitude: 106.8456,
            locationName: 'Jakarta, Indonesia',
          ),
        ),
      );

      await tester.pump();

      expect(find.byType(FlutterMap), findsOneWidget);
      expect(find.text('Lokasi Peta'), findsOneWidget);
      expect(find.text('Jakarta, Indonesia'), findsOneWidget);
    },
  );

  testWidgets(
    'QcumberMiniOsmPreview renders non-interactive mini map with marker',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 260,
              child: QcumberMiniOsmPreview(
                latitude: -6.2088,
                longitude: 106.8456,
              ),
            ),
          ),
        ),
      );

      await tester.pump();

      final mapWidget = tester.widget<FlutterMap>(find.byType(FlutterMap));
      expect(
        mapWidget.options.interactionOptions.flags,
        InteractiveFlag.none,
      );
      expect(find.byType(MarkerLayer), findsOneWidget);
      expect(find.text('© OpenStreetMap'), findsOneWidget);
    },
  );
}
