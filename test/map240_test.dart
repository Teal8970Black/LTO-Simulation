import 'package:appdev_final/coponents/npc.dart';
import 'package:appdev_final/game/driving_game.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pedestrians avoid collidable map objects', () {
    final manager = NpcManager();
    final pedestrian = PedestrianNpc(
      worldX: 100,
      worldY: 100,
      angle: 0,
      outfitIndex: 0,
    );
    manager.npcs.add(pedestrian);
    final obstacle = WorldProp(
      worldX: 126,
      worldY: 100,
      kind: PropKind.tree,
      worldWidth: 32,
      worldHeight: 32,
      collisionWidth: 16,
      collisionDepth: 16,
    );

    manager.update(
      0.1,
      getTileAtWorld: (_, _) => TileType.crosswalkH,
      signalTimer: 0,
      worldProps: [obstacle],
    );

    expect(pedestrian.worldX, 100);
    expect(pedestrian.worldY, 100);
    expect(pedestrian.angle, isNot(0));
  });

  testWidgets('loads map240 roads and placed objects', (tester) async {
    final sim = LTODrivingSim();
    await tester.runAsync(() async {
      await sim.loadTiledMap().timeout(const Duration(seconds: 30));
    });

    expect(sim.mapCols, 240);
    expect(sim.mapRows, 240);
    expect(sim.isOffRoad, isFalse);
    expect((sim.playerCar.y / LTODrivingSim.tileSize).floor(), sim.mapRows - 1);
    expect(
      sim.worldGrid
          .expand((row) => row)
          .where((tile) => tile == TileType.asphalt),
      isNotEmpty,
    );
    expect(sim.worldProps, isNotEmpty);
    expect(
      sim.worldProps.where((prop) => prop.kind == PropKind.trafficLight),
      hasLength(8),
    );
    final signs = sim.worldProps.where(
      (prop) => prop.kind == PropKind.roadSign,
    );
    expect(signs, isNotEmpty);
    expect(
      signs.every(
        (prop) =>
            prop.hasCollision &&
            prop.tiledGid != null &&
            prop.tiledGid! >= 507 &&
            prop.tiledGid! < 747 &&
            prop.worldWidth > 0 &&
            prop.worldHeight > 0 &&
            prop.collisionWidth > 0 &&
            prop.collisionDepth > 0,
      ),
      isTrue,
    );
    expect(
      signs
          .where(
            (prop) =>
                prop.signName != 'sign_cone' &&
                prop.signName != 'sign_fire_hydrant',
          )
          .every(
            (prop) => prop.collisionWidth == 8 && prop.collisionDepth == 8,
          ),
      isTrue,
    );
    final trees = sim.worldProps.where((prop) => prop.kind == PropKind.tree);
    expect(trees, hasLength(275));
    expect(
      trees.every(
        (prop) =>
            prop.hasCollision &&
            prop.tiledGid != null &&
            prop.tiledGid! >= 750 &&
            prop.tiledGid! <= 754 &&
            prop.collisionWidth > 0 &&
            prop.collisionDepth > 0,
      ),
      isTrue,
    );
    final buildings = sim.worldProps.where((prop) => prop.buildingKind != null);
    expect(buildings, hasLength(64));
    expect(
      buildings.where((prop) => prop.buildingKind!.name.startsWith('building')),
      hasLength(57),
    );
    expect(
      buildings.every(
        (prop) =>
            prop.worldWidth > 0 &&
            prop.worldHeight > 0 &&
            prop.buildingKind != null &&
            prop.collisionWidth > 0 &&
            prop.collisionDepth > 0,
      ),
      isTrue,
    );
    expect(
      buildings.map((prop) => prop.buildingKind!.name),
      containsAll({
        'building1_6w',
        'building1_8w',
        'building1_10w',
        'building2_6w',
        'building2_8w',
        'building2_10w',
        'building3_3w',
        'building3_4w',
        'building3_6w',
        'building4_8w',
        'building4_12w',
        'building4_16w',
        'building5_8w',
        'building5_12w',
        'building5_16w',
        'building6_8w',
        'building6_12w',
        'building6_16w',
      }),
    );
    expect(sim.worldProps.every((prop) => prop.hasCollision), isTrue);
    expect(sim.roadZones, isNotEmpty);
  });
}
