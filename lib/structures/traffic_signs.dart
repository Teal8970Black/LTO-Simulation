import 'dart:ui' as ui;

import 'package:flame/flame.dart';
import 'package:flutter/material.dart';

class SignSpriteSheet {
  static ui.Image? _sheet;
  static const double tileSize = 16.0;

  // Map Tiled object names to [row, col] (0-indexed; Row 8 in image = row 7).
  static const List<List<String>> _signRows = [
    [
      'sign_barrier_h',
      'sign_barrier_v',
      'sign_barricade',
      'sign_roundabout_island',
      'sign_cone',
      'sign_fire_hydrant',
      'sign_chevron',
      'sign_stop',
      'sign_give_way',
    ],
    [
      'sign_no_entry',
      'sign_no_cars',
      'sign_no_motorcycles',
      'sign_no_trucks',
      'sign_no_bicycles',
      'sign_no_handcarts',
      'sign_no_left_turn',
      'sign_no_right_turn',
      'sign_no_u_turn',
      'sign_no_parking',
      'sign_no_passing',
      'sign_no_overtaking',
      'sign_no_horn',
      'sign_speed_30',
      'sign_speed_40',
      'sign_speed_50',
    ],
    [
      'sign_speed_60',
      'sign_speed_100',
      'sign_min_speed_40',
      'sign_end_speed_60',
      'sign_width_2m',
      'sign_height_3_5m',
      'sign_checkpoint',
      'sign_go_straight',
      'sign_turn_left',
      'sign_keep_right',
      'sign_pass_either_side',
      'sign_turn_right_ahead',
      'sign_two_way_ahead',
      'sign_roundabout_mandatory',
      'sign_one_way_right',
      'sign_one_way_straight',
    ],
    [
      'sign_stop_here',
      'sign_no_stopping',
      'sign_no_parking_blue',
      'sign_no_loading',
      'sign_no_waiting',
      'sign_loading_zone',
      'sign_loading_unloading',
      'sign_2h_parking',
      'sign_1h_parking',
      'sign_bus_stop',
      'sign_tow_away',
      'sign_parking_area',
      'sign_no_pedestrians',
      'sign_priority_road',
      'sign_sharp_curve_junction',
      'sign_winding_road_s',
    ],
    [
      'sign_sharp_turn',
      'sign_winding_road_w',
      'sign_slippery_road',
      'sign_side_road',
      'sign_t_junction',
      'sign_y_junction',
      'sign_crossroads',
      'sign_staggered_road',
      'sign_merging_traffic',
      'sign_roundabout_warning',
      'sign_traffic_lights_ahead',
      'sign_steep_descent',
      'sign_give_way_ahead',
      'sign_road_narrows',
      'sign_narrow_bridge',
      'sign_two_way_traffic',
    ],
    [
      'sign_uneven_road',
      'sign_falling_rocks',
      'sign_ped_crossing_warn',
      'sign_children_warn',
      'sign_steep_grade',
      'sign_loose_gravel',
      'sign_road_work',
      'sign_detour',
      'sign_railroad_x',
      'sign_level_crossing',
      'sign_obstacle',
      'sign_crosswind',
      'sign_ped_crossing_hv',
      'sign_school_zone',
      'sign_pwd_crossing',
      'sign_bicycle_crossing',
    ],
    [
      'sign_town_dir',
      'sign_city_dir',
      'sign_exit',
      'sign_arrow_dir',
      'sign_tourist_area',
      'sign_route_5',
      'sign_ah26',
      'sign_km_post',
      'sign_end_route',
      'sign_expressway_x',
      'sign_hospital',
      'sign_first_aid',
      'sign_telephone',
      'sign_gas_station',
      'sign_parking_svc',
      'sign_service_zone',
    ],
    [
      'sign_rest_area',
      'sign_info',
      'sign_ferry',
      'sign_refreshments',
      'sign_airport',
      'sign_wc',
    ],
  ];

  static final Map<String, List<int>> signGridMap = {
    for (int row = 0; row < _signRows.length; row++)
      for (int col = 0; col < _signRows[row].length; col++)
        _signRows[row][col]: [row + 7, col],
    for (int row = 0; row < _signRows.length; row++)
      for (int col = 0; col < _signRows[row].length; col++)
        if (RegExp(r'_[nsew]$').hasMatch(_signRows[row][col]))
          _signRows[row][col].replaceFirst(RegExp(r'_[nsew]$'), ''): [
            row + 7,
            col,
          ],
  };

  static Future<void> load() async {
    _sheet = await Flame.images.load('../tiles/tileset240.png');
  }

  /// Draws a sign post + the sliced 16x16 sign face in 2.5D perspective
  static void drawSign(
    Canvas canvas, {
    required String signName,
    required double x,
    required double baseY,
    required double scale,
    ui.Image? tileImage,
    Rect? tileSourceRect,
  }) {
    final coords = signGridMap[signName];
    final ui.Image? sheet = tileImage ?? _sheet;
    if (sheet == null || (tileSourceRect == null && coords == null)) return;

    final double postW = 4.0 * scale;
    final double postH = 55.0 * scale;
    final double boardSize = 48.0 * scale;
    final bool hasPole =
        signName != 'sign_cone' && signName != 'sign_fire_hydrant';

    // 1. Ground shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(x, baseY),
        width: 18 * scale,
        height: 5 * scale,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.25),
    );

    // 2. Metal pole
    if (hasPole) {
      canvas.drawRect(
        Rect.fromLTWH(x - postW / 2, baseY - postH, postW, postH),
        Paint()..color = const Color(0xFF757575),
      );
    }

    // 3. Sign sprite from tileset240.png
    final Rect srcRect =
        tileSourceRect ??
        Rect.fromLTWH(
          coords![1] * tileSize,
          coords[0] * tileSize,
          tileSize,
          tileSize,
        );
    final dstRect = Rect.fromLTWH(
      x - boardSize / 2,
        baseY - (hasPole ? postH + boardSize * 0.85 : boardSize),
      boardSize,
      boardSize,
    );

    canvas.drawImageRect(
      sheet,
      srcRect,
      dstRect,
      Paint()..filterQuality = FilterQuality.high,
    );
  }
}
