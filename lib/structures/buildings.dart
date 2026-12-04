import 'dart:ui' as ui;
import 'package:flame/flame.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/material.dart';

enum BuildingKind {
  hotel,
  hospital,
  school,
  building1_6w,
  building1_8w,
  building1_10w,
  building2_6w,
  building2_8w,
  building2_10w,
  building3_3w,
  building3_4w,
  building3_6w,
  building4_8w,
  building4_12w,
  building4_16w,
  building5_8w,
  building5_12w,
  building5_16w,
  building6_8w,
  building6_12w,
  building6_16w,
}

class BuildingSprites {
    // Loads the 2D PNG asset for 2.5D billboard rendering in GameRenderer
  static Future<ui.Image> createHospital() async {
      return await Flame.images.load('../tiles/objects/hospital.png');
  }
  // 1. Apartment (Widened to 320x380 with 4 window columns)
  static Future<ui.Image> createApartment() async {
    const double w = 320;
    const double h = 380;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Main building body & roof trim
    canvas.drawRect(
      const Rect.fromLTWH(20, 20, w - 40, h - 20),
      Paint()..color = const Color(0xFF90A4AE),
    );
    canvas.drawRect(
      const Rect.fromLTWH(14, 12, w - 28, 16),
      Paint()..color = const Color(0xFF455A64),
    );

    // 4 floors x 4 columns of apartment windows
    for (int floor = 0; floor < 4; floor++) {
      for (int col = 0; col < 4; col++) {
        final double wx = 40 + col * 64.0;
        final double wy = 46 + floor * 66.0;
        final bool lit = (floor + col) % 3 == 0;
        canvas.drawRect(
          Rect.fromLTWH(wx, wy, 42, 42),
          Paint()
            ..color = lit ? const Color(0xFFFFF59D) : const Color(0xFF37474F),
        );
      }
    }

    // Entrance door
    canvas.drawRect(
      const Rect.fromLTWH(w / 2 - 26, h - 62, 52, 62),
      Paint()..color = const Color(0xFF263238),
    );

    return recorder.endRecording().toImage(w.toInt(), h.toInt());
  }

  // 2. Hospital (Wide medical center: 580x340 with 7 window columns)
  // static Future<ui.Image> createHospital() async {
  //   const double w = 580;
  //   const double h = 340;
  //   final recorder = ui.PictureRecorder();
  //   final canvas = Canvas(recorder);

  //   // Main sprawling white hospital facade & blue roof trim
  //   canvas.drawRect(
  //     const Rect.fromLTWH(20, 40, w - 40, h - 40),
  //     Paint()..color = const Color(0xFFFAFAFA),
  //   );
  //   canvas.drawRect(
  //     const Rect.fromLTWH(14, 30, w - 28, 16),
  //     Paint()..color = const Color(0xFF0277BD),
  //   );

  //   // Subtle side wing accents so the wide building has depth
  //   final wingPaint = Paint()..color = const Color(0xFFECEFF1);
  //   canvas.drawRect(const Rect.fromLTWH(20, 46, 130, h - 46), wingPaint);
  //   canvas.drawRect(const Rect.fromLTWH(w - 150, 46, 130, h - 46), wingPaint);

  //   // Red Cross emblem centered at the top
  //   final crossPaint = Paint()..color = const Color(0xFFD32F2F);
  //   canvas.drawRect(Rect.fromLTWH(w / 2 - 10, 52, 20, 48), crossPaint);
  //   canvas.drawRect(Rect.fromLTWH(w / 2 - 24, 66, 48, 20), crossPaint);

  //   // 3 floors x 7 columns of hospital windows
  //   final winPaint = Paint()..color = const Color(0xFFB3E5FC);
  //   for (int floor = 0; floor < 3; floor++) {
  //     for (int col = 0; col < 7; col++) {
  //       canvas.drawRect(
  //         Rect.fromLTWH(44 + col * 73.0, 114 + floor * 54.0, 50, 36),
  //         winPaint,
  //       );
  //     }
  //   }

  //   // Wide Emergency / Ambulance Drop-off Canopy
  //   canvas.drawRect(
  //     const Rect.fromLTWH(w / 2 - 80, h - 60, 160, 60),
  //     Paint()..color = const Color(0xFF0288D1),
  //   );
  //   canvas.drawRect(
  //     const Rect.fromLTWH(w / 2 - 44, h - 44, 88, 44),
  //     Paint()..color = const Color(0xFFE1F5FE),
  //   );

  //   return recorder.endRecording().toImage(w.toInt(), h.toInt());
  // }


  // 3A. Large School Building (Multi-story apartment-like academic building: 340x390)
  static Future<ui.Image> createSchool() async {
    const double w = 340;
    const double h = 390;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Warm cream-ochre academic facade
    canvas.drawRect(
      const Rect.fromLTWH(20, 44, w - 40, h - 44),
      Paint()..color = const Color(0xFFFFECB3),
    );

    // Terracotta flat roof cornice
    canvas.drawRect(
      const Rect.fromLTWH(12, 34, w - 24, 14),
      Paint()..color = const Color(0xFF5D4037),
    );

    // Center clock pediment at the roofline
    canvas.drawRect(
      const Rect.fromLTWH(w / 2 - 34, 8, 68, 36),
      Paint()..color = const Color(0xFFFFE082),
    );
    canvas.drawCircle(
      const Offset(w / 2, 26),
      14,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      const Offset(w / 2, 26),
      14,
      Paint()
        ..color = const Color(0xFF3E2723)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    // 3 floors x 4 columns of classroom windows
    final winPaint = Paint()..color = const Color(0xFF81D4FA);
    for (int floor = 0; floor < 3; floor++) {
      for (int col = 0; col < 4; col++) {
        canvas.drawRect(
          Rect.fromLTWH(42 + col * 68.0, 68 + floor * 78.0, 46, 50),
          winPaint,
        );
      }
    }

    // Double school entrance doors
    canvas.drawRect(
      const Rect.fromLTWH(w / 2 - 36, h - 72, 72, 72),
      Paint()..color = const Color(0xFF6D4C41),
    );

    return recorder.endRecording().toImage(w.toInt(), h.toInt());
  }

  // 3B. Small Schoolhouse (Compact single-story version: 280x210)
  static Future<ui.Image> createSmallSchool() async {
    const double w = 280;
    const double h = 210;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Warm yellow-ochre schoolhouse walls
    canvas.drawRect(
      const Rect.fromLTWH(20, 54, w - 40, h - 54),
      Paint()..color = const Color(0xFFFFECB3),
    );

    // Sloped roof
    final roof = Path()
      ..moveTo(10, 54)
      ..lineTo(w / 2, 14)
      ..lineTo(w - 10, 54)
      ..close();
    canvas.drawPath(roof, Paint()..color = const Color(0xFF5D4037));

    // Clock circle above entrance
    canvas.drawCircle(
      const Offset(w / 2, 78),
      15,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      const Offset(w / 2, 78),
      15,
      Paint()
        ..color = const Color(0xFF3E2723)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    // Two side classroom windows
    final winPaint = Paint()..color = const Color(0xFF81D4FA);
    canvas.drawRect(const Rect.fromLTWH(40, 108, 46, 42), winPaint);
    canvas.drawRect(const Rect.fromLTWH(w - 86, 108, 46, 42), winPaint);

    // Double wooden school doors
    canvas.drawRect(
      const Rect.fromLTWH(w / 2 - 26, h - 64, 52, 64),
      Paint()..color = const Color(0xFF6D4C41),
    );

    return recorder.endRecording().toImage(w.toInt(), h.toInt());
  }

  // 4. Hotel Building (Taller & wider luxury tower: 360x520)
  static Future<ui.Image> createHotel() async {
    const double w = 360;
    const double h = 520;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Sleek navy-slate high-rise tower
    canvas.drawRect(
      const Rect.fromLTWH(24, 32, w - 48, h - 32),
      Paint()..color = const Color(0xFF37474F),
    );

    // Decorative gold rooftop crown & spire
    canvas.drawRect(
      const Rect.fromLTWH(16, 20, w - 32, 18),
      Paint()..color = const Color(0xFFFFB300),
    );
    canvas.drawRect(
      const Rect.fromLTWH(w / 2 - 48, 8, 96, 14),
      Paint()..color = const Color(0xFFFFCA28),
    );

    // 6 floors x 4 columns of illuminated hotel windows
    for (int floor = 0; floor < 6; floor++) {
      for (int col = 0; col < 4; col++) {
        final bool lit = (floor + col).isEven;
        canvas.drawRect(
          Rect.fromLTWH(48 + col * 72.0, 56 + floor * 64.0, 46, 42),
          Paint()
            ..color = lit ? const Color(0xFFFFE082) : const Color(0xFF546E7A),
        );
      }
    }

    // Grand gold hotel entrance awning & red carpet runner
    canvas.drawRect(
      const Rect.fromLTWH(w / 2 - 54, h - 64, 108, 64),
      Paint()..color = const Color(0xFFFFA000),
    );
    canvas.drawRect(
      const Rect.fromLTWH(w / 2 - 24, h - 46, 48, 46),
      Paint()..color = const Color(0xFFC62828),
    );

    return recorder.endRecording().toImage(w.toInt(), h.toInt());
  }
}

class BuildingSpec {
  final String asset;
  final double widthTiles; // footprint width in world tiles
  final double collisionWidth;
  final double collisionDepth;

  const BuildingSpec(
    this.asset,
    this.widthTiles, {
    required this.collisionWidth,
    required this.collisionDepth,
  });
}

const Map<BuildingKind, BuildingSpec> kBuildingSpecs = {
  BuildingKind.hotel: BuildingSpec(
    'assets/tiles/objects/hotel.png',
    6,
    collisionWidth: 384,
    collisionDepth: 128,
  ),
  BuildingKind.hospital: BuildingSpec(
    'assets/tiles/objects/hospital.png',
    8,
    collisionWidth: 512,
    collisionDepth: 128,
  ),
  BuildingKind.school: BuildingSpec(
    'assets/tiles/objects/school.png',
    8,
    collisionWidth: 512,
    collisionDepth: 128,
  ),
  BuildingKind.building1_6w: BuildingSpec(
    'assets/tiles/objects/building1_6w.png',
    6,
    collisionWidth: 384,
    collisionDepth: 128,
  ),
  BuildingKind.building1_8w: BuildingSpec(
    'assets/tiles/objects/building1_8w.png',
    8,
    collisionWidth: 512,
    collisionDepth: 128,
  ),
  BuildingKind.building1_10w: BuildingSpec(
    'assets/tiles/objects/building1_10w.png',
    10,
    collisionWidth: 640,
    collisionDepth: 128,
  ),
  BuildingKind.building2_6w: BuildingSpec(
    'assets/tiles/objects/building2_6w.png',
    6,
    collisionWidth: 384,
    collisionDepth: 128,
  ),
  BuildingKind.building2_8w: BuildingSpec(
    'assets/tiles/objects/building2_8w.png',
    8,
    collisionWidth: 512,
    collisionDepth: 128,
  ),
  BuildingKind.building2_10w: BuildingSpec(
    'assets/tiles/objects/building2_10w.png',
    10,
    collisionWidth: 640,
    collisionDepth: 128,
  ),
  BuildingKind.building3_3w: BuildingSpec(
    'assets/tiles/objects/building3_3w.png',
    3,
    collisionWidth: 192,
    collisionDepth: 128,
  ),
  BuildingKind.building3_4w: BuildingSpec(
    'assets/tiles/objects/building3_4w.png',
    4,
    collisionWidth: 256,
    collisionDepth: 128,
  ),
  BuildingKind.building3_6w: BuildingSpec(
    'assets/tiles/objects/building3_6w.png',
    6,
    collisionWidth: 384,
    collisionDepth: 128,
  ),
  BuildingKind.building4_8w: BuildingSpec(
    'assets/tiles/objects/building4_8w.png',
    8,
    collisionWidth: 512,
    collisionDepth: 128,
  ),
  BuildingKind.building4_12w: BuildingSpec(
    'assets/tiles/objects/building4_12w.png',
    12,
    collisionWidth: 768,
    collisionDepth: 128,
  ),
  BuildingKind.building4_16w: BuildingSpec(
    'assets/tiles/objects/building4_16w.png',
    16,
    collisionWidth: 1024,
    collisionDepth: 128,
  ),
  BuildingKind.building5_8w: BuildingSpec(
    'assets/tiles/objects/building5_8w.png',
    8,
    collisionWidth: 512,
    collisionDepth: 128,
  ),
  BuildingKind.building5_12w: BuildingSpec(
    'assets/tiles/objects/building5_12w.png',
    12,
    collisionWidth: 768,
    collisionDepth: 128,
  ),
  BuildingKind.building5_16w: BuildingSpec(
    'assets/tiles/objects/building5_16w.png',
    16,
    collisionWidth: 1024,
    collisionDepth: 128,
  ),
  BuildingKind.building6_8w: BuildingSpec(
    'assets/tiles/objects/building6_8w.png',
    8,
    collisionWidth: 512,
    collisionDepth: 128,
  ),
  BuildingKind.building6_12w: BuildingSpec(
    'assets/tiles/objects/building6_12w.png',
    12,
    collisionWidth: 768,
    collisionDepth: 128,
  ),
  BuildingKind.building6_16w: BuildingSpec(
    'assets/tiles/objects/building6_16w.png',
    16,
    collisionWidth: 1024,
    collisionDepth: 128,
  ),
};

/// Maps the Tiled object name to a kind: building_hotel, building_hospital, building_school
BuildingKind? buildingKindFromName(String name) {
  switch (name) {
    case 'building_hotel':
    case 'hotel':
      return BuildingKind.hotel;
    case 'building_hospital':
    case 'hospital':
      return BuildingKind.hospital;
    case 'building_school':
    case 'school':
      return BuildingKind.school;
    case 'building1_6w':
      return BuildingKind.building1_6w;
    case 'building1_8w':
      return BuildingKind.building1_8w;
    case 'building1_10w':
      return BuildingKind.building1_10w;
    case 'building2_6w':
      return BuildingKind.building2_6w;
    case 'building2_8w':
      return BuildingKind.building2_8w;
    case 'building2_10w':
      return BuildingKind.building2_10w;
    case 'building3_3w':
      return BuildingKind.building3_3w;
    case 'building3_4w':
      return BuildingKind.building3_4w;
    case 'building3_6w':
      return BuildingKind.building3_6w;
    case 'building4_8w':
      return BuildingKind.building4_8w;
    case 'building4_12w':
      return BuildingKind.building4_12w;
    case 'building4_16w':
      return BuildingKind.building4_16w;
    case 'building5_8w':
      return BuildingKind.building5_8w;
    case 'building5_12w':
      return BuildingKind.building5_12w;
    case 'building5_16w':
      return BuildingKind.building5_16w;
    case 'building6_8w':
      return BuildingKind.building6_8w;
    case 'building6_12w':
      return BuildingKind.building6_12w;
    case 'building6_16w':
      return BuildingKind.building6_16w;
  }
  return null;
}

class BuildingSprite {
  final ui.Image image;
  final Rect src; // trimmed (visible) area of the image
  BuildingSprite(this.image, this.src);
  double get aspect => src.height / src.width;
}

/// Loads a PNG and finds the bounding box of its non-transparent pixels.
Future<BuildingSprite> loadBuildingSprite(String asset) async {
  final data = await rootBundle.load(asset);
  final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
  final img = (await codec.getNextFrame()).image;
  final bytes = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;

  int minX = img.width, minY = img.height, maxX = 0, maxY = 0;
  for (int y = 0; y < img.height; y++) {
    for (int x = 0; x < img.width; x++) {
      final a = bytes.getUint8((y * img.width + x) * 4 + 3);
      if (a > 10) {
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
  }
  if (minX == img.width) {
    return BuildingSprite(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
    );
  }
  return BuildingSprite(
    img,
    Rect.fromLTRB(minX.toDouble(), minY.toDouble(),
        (maxX + 1).toDouble(), (maxY + 1).toDouble()),
  );
}

Future<Map<BuildingKind, BuildingSprite>> loadAllBuildings() async {
  final out = <BuildingKind, BuildingSprite>{};
  for (final e in kBuildingSpecs.entries) {
    out[e.key] = await loadBuildingSprite(e.value.asset);
  }
  return out;
}