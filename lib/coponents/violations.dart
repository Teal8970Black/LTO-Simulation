/// Central catalog of all LTO traffic sign, traffic light, road marking,
/// pedestrian, and scenario violations.
class ViolationDefinition {
  final String id;
  final String component;
  final String title;
  final String description;
  final int deduction;

  const ViolationDefinition({
    required this.id,
    required this.component,
    required this.title,
    required this.description,
    required this.deduction,
  });

  String get hudBannerText => '$title (-$deduction)';
}

class ViolationCatalog {
  ViolationCatalog._();

  // =========================================================================
  // TRAFFIC LIGHT & TRAFFIC SIGNS
  // =========================================================================
  static const ViolationDefinition beatRedLight = ViolationDefinition(
    id: 'beat_red_light',
    component: 'Traffic Light',
    title: 'BEAT RED LIGHT',
    description: 'Entered the intersection while the traffic light was red.',
    deduction: 15,
  );

  static const ViolationDefinition disregardedStopSign = ViolationDefinition(
    id: 'disregarded_stop_sign',
    component: 'Stop Sign',
    title: 'DID NOT YIELD TO STOP SIGN',
    description: 'Failed to make a full 2-second stop before passing a stop sign.',
    deduction: 10,
  );

  static const ViolationDefinition overspeeding = ViolationDefinition(
    id: 'overspeeding',
    component: 'Speed Limit',
    title: 'OVERSPEEDING',
    description: 'Exceeded the active road, zone, or school zone speed limit.',
    deduction: 10,
  );

  static const ViolationDefinition wrongWaySign = ViolationDefinition(
    id: 'wrong_way_sign',
    component: 'One-Way Sign',
    title: 'WRONG WAY / COUNTERFLOW',
    description: 'Entered or turned against the direction indicated by a one-way sign.',
    deduction: 15,
  );

  static const ViolationDefinition illegalUTurn = ViolationDefinition(
    id: 'illegal_u_turn',
    component: 'No U-Turn Sign',
    title: 'ILLEGAL U-TURN',
    description: 'Executed a 180-degree U-turn in a No U-Turn zone.',
    deduction: 10,
  );

  // =========================================================================
  // PEDESTRIAN & ROAD DISCIPLINE
  // =========================================================================
  static const ViolationDefinition failedToYieldPedestrian = ViolationDefinition(
    id: 'failed_to_yield_pedestrian',
    component: 'Pedestrian Safety',
    title: 'FAILED TO YIELD TO PEDESTRIAN',
    description: 'Drove too close to a pedestrian without yielding right of way.',
    deduction: 20,
  );

  static const ViolationDefinition failedToYieldCrosswalk = ViolationDefinition(
    id: 'failed_to_yield_crosswalk',
    component: 'Pedestrian Crossing',
    title: 'FAILED TO YIELD AT CROSSWALK',
    description: 'Failed to slow down or yield at a pedestrian crossing with nearby pedestrians.',
    deduction: 15,
  );

  static const ViolationDefinition offRoadDriving = ViolationDefinition(
    id: 'off_road_driving',
    component: 'Road Discipline',
    title: 'DRIVING ON SIDEWALK / GRASS',
    description: 'Drove off the paved roadway onto a sidewalk or grassy area.',
    deduction: 5,
  );

  // =========================================================================
  // ROAD MARKINGS
  // =========================================================================
  static const ViolationDefinition wrongWayOneWayRoad = ViolationDefinition(
    id: 'wrong_way_one_way_road',
    component: 'One-Way Road',
    title: 'WRONG WAY ON ONE-WAY STREET',
    description: 'Drove against the designated traffic flow on a one-way street.',
    deduction: 15,
  );

  static const ViolationDefinition illegalSolidWhiteLaneChange = ViolationDefinition(
    id: 'illegal_solid_white_lane_change',
    component: 'Solid White Line',
    title: 'ILLEGAL LANE CHANGE ON SOLID WHITE',
    description: 'Crossed a solid white lane divider where lane changes are prohibited.',
    deduction: 10,
  );

  static const ViolationDefinition crossedSolidYellowLine = ViolationDefinition(
    id: 'crossed_solid_yellow_line',
    component: 'Solid Yellow Line',
    title: 'CROSSED SOLID YELLOW LINE',
    description: 'Crossed a solid or double solid yellow centerline into oncoming traffic.',
    deduction: 15,
  );

  static const ViolationDefinition counterflowOncomingLane = ViolationDefinition(
    id: 'counterflow_oncoming_lane',
    component: 'Road Discipline',
    title: 'COUNTERFLOWING IN ONCOMING LANE',
    description: 'Drove in the opposing lane of a two-way road.',
    deduction: 10,
  );

  // =========================================================================
  // SCENARIO-SPECIFIC LTO RULES
  // =========================================================================
  static const ViolationDefinition stoppedInYellowBox = ViolationDefinition(
    id: 'stopped_in_yellow_box',
    component: 'Yellow Box',
    title: 'DO NOT STOP IN YELLOW BOX',
    description: 'Stopped inside an intersection box junction.',
    deduction: 15,
  );

  static const ViolationDefinition expresswayBelowMinSpeed = ViolationDefinition(
    id: 'expressway_below_min_speed',
    component: 'Expressway',
    title: 'BELOW 40 KM/H MIN SPEED',
    description: 'Drove below the minimum speed limit on the expressway.',
    deduction: 10,
  );

  static const ViolationDefinition rotundaWrongWay = ViolationDefinition(
    id: 'rotunda_wrong_way',
    component: 'Rotunda',
    title: 'WRONG WAY IN ROTUNDA (GO CCW)',
    description: 'Circulated clockwise instead of counter-clockwise inside a rotunda.',
    deduction: 15,
  );

  static const ViolationDefinition illegalNoParkingStop = ViolationDefinition(
    id: 'illegal_no_parking_stop',
    component: 'No Parking Zone',
    title: 'ILLEGAL STOPPING NEAR CROSSWALK/JUNCTION',
    description: 'Stopped in a prohibited No Parking zone near a crosswalk or junction.',
    deduction: 10,
  );

  static const ViolationDefinition unsafeHighSpeedLaneChange = ViolationDefinition(
    id: 'unsafe_high_speed_lane_change',
    component: 'Lane Discipline',
    title: 'UNSAFE HIGH-SPEED LANE CROSSING',
    description: 'Crossed lane markings at an unsafe high speed on a multi-lane road.',
    deduction: 10,
  );

  static const Map<String, ViolationDefinition> byId = {
    'beat_red_light': beatRedLight,
    'disregarded_stop_sign': disregardedStopSign,
    'overspeeding': overspeeding,
    'wrong_way_sign': wrongWaySign,
    'illegal_u_turn': illegalUTurn,
    'failed_to_yield_pedestrian': failedToYieldPedestrian,
    'failed_to_yield_crosswalk': failedToYieldCrosswalk,
    'off_road_driving': offRoadDriving,
    'wrong_way_one_way_road': wrongWayOneWayRoad,
    'illegal_solid_white_lane_change': illegalSolidWhiteLaneChange,
    'crossed_solid_yellow_line': crossedSolidYellowLine,
    'counterflow_oncoming_lane': counterflowOncomingLane,
    'stopped_in_yellow_box': stoppedInYellowBox,
    'expressway_below_min_speed': expresswayBelowMinSpeed,
    'rotunda_wrong_way': rotundaWrongWay,
    'illegal_no_parking_stop': illegalNoParkingStop,
    'unsafe_high_speed_lane_change': unsafeHighSpeedLaneChange,
  };
}
