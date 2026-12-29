import 'package:material_ui/material_ui.dart';

// Scenes
import '../demos/demo_scene.dart' hide Colors;
import '../rapier/base_scene.dart' hide Colors;
import '../rapier/physics_scene.dart';
import '../rapier/compound_scene.dart';
import '../rapier/double_pendulum.dart';
import '../rapier/newton_cradle.dart';
import '../rapier/character_controller_scene.dart';
import '../rapier/heightfield_scene.dart';
import '../rapier/scene_query_scene.dart';

/// Tutorial scene selector toolbar
class M3TutorialControlWidget extends StatefulWidget {
  final Future<void> Function(M3Scene scene) onLoadScene;
  final int initialSceneIndex;

  const M3TutorialControlWidget({super.key, required this.onLoadScene, this.initialSceneIndex = 1});

  @override
  State<M3TutorialControlWidget> createState() => _M3TutorialControlWidgetState();
}

class _M3TutorialControlWidgetState extends State<M3TutorialControlWidget> {
  static const separateWidget = SizedBox(width: 2, height: 2);
  late int _selectedSceneIndex;
  int _selectedPhysicsSubIndex = 0; // cycles 0-6 through the physics scenes

  @override
  void initState() {
    super.initState();
    _selectedSceneIndex = widget.initialSceneIndex;
  }

  void _selectAndLoad(int index, M3Scene scene) {
    setState(() {
      _selectedSceneIndex = index;
    });
    widget.onLoadScene(scene);
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton.small(
            heroTag: 'scene_01',
            backgroundColor: _selectedSceneIndex == 1 ? Colors.cyan : null,
            onPressed: () => _selectAndLoad(1, CubeScene_01()),
            child: const Icon(Icons.filter_1),
          ),
          const SizedBox(width: 4),
          FloatingActionButton.small(
            heroTag: 'scene_02',
            backgroundColor: _selectedSceneIndex == 2 ? Colors.cyan : null,
            onPressed: () => _selectAndLoad(2, SkyboxScene_02()),
            child: const Icon(Icons.filter_2),
          ),
          separateWidget,
          FloatingActionButton.small(
            heroTag: 'scene_03',
            backgroundColor: _selectedSceneIndex == 3 ? Colors.cyan : null,
            onPressed: () => _selectAndLoad(3, PrimitivesScene_03()),
            child: const Icon(Icons.filter_3),
          ),
          separateWidget,
          FloatingActionButton.small(
            heroTag: 'scene_04',
            backgroundColor: _selectedSceneIndex == 4 ? Colors.cyan : null,
            onPressed: () => _selectAndLoad(4, ObjTeapotScene_04()),
            child: const Icon(Icons.filter_4),
          ),
          separateWidget,
          FloatingActionButton.small(
            heroTag: 'scene_05',
            backgroundColor: _selectedSceneIndex == 5 ? Colors.cyan : null,
            onPressed: () => _selectAndLoad(5, AnimatedScene_05()),
            child: const Icon(Icons.filter_5),
          ),
          separateWidget,
          FloatingActionButton.small(
            heroTag: 'scene_06',
            backgroundColor: _selectedSceneIndex == 6 ? Colors.cyan : null,
            onPressed: () => _selectAndLoad(6, TerrainScene_06()),
            child: const Icon(Icons.terrain),
          ),
          separateWidget,
          FloatingActionButton.small(
            heroTag: 'scene_07',
            backgroundColor: _selectedSceneIndex == 7 ? Colors.cyan : null,
            onPressed: () {
              setState(() {
                _selectedSceneIndex = 7;
                _selectedPhysicsSubIndex = (_selectedPhysicsSubIndex + 1) % 7;
              });
              final M3Scene physicsScene;
              switch (_selectedPhysicsSubIndex) {
                case 0:
                  physicsScene = PhysicsScene_07();
                case 1:
                  physicsScene = BaseScene.createPhysicsScene((p) => PhysicsScene(physics: p));
                case 2:
                  physicsScene = BaseScene.createPhysicsScene((p) => CompoundScene(physics: p));
                case 3:
                  physicsScene = BaseScene.createPhysicsScene((p) => DoublePendulumScene(physics: p));
                case 4:
                  physicsScene = BaseScene.createPhysicsScene((p) => NewtonCradleScene(physics: p));
                case 5:
                  physicsScene = BaseScene.createPhysicsScene((p) => CharacterControllerScene(physics: p));
                case 6:
                  physicsScene = BaseScene.createPhysicsScene((p) => HeightfieldScene(physics: p));
                case _:
                  physicsScene = BaseScene.createPhysicsScene((p) => SceneQueryScene(physics: p));
              }
              widget.onLoadScene(physicsScene);
            },
            child: Text(
              'Phys$_selectedPhysicsSubIndex',
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
            ),
          ),
          separateWidget,
          FloatingActionButton.small(
            heroTag: 'scene_08',
            backgroundColor: _selectedSceneIndex == 8 ? Colors.cyan : null,
            onPressed: () => _selectAndLoad(8, Text3DScene_08()),
            child: const Icon(Icons.filter_8),
          ),
          separateWidget,
          /*
          FloatingActionButton.small(
            heroTag: 'scene_09',
            backgroundColor: _selectedSceneIndex == 9 ? Colors.cyan : null,
            onPressed: () => _selectAndLoad(9, PbrTestScene_09()),
            child: const Icon(Icons.filter_9),
          ),
          separateWidget,
          */
          FloatingActionButton.small(
            heroTag: 'scene_10',
            backgroundColor: _selectedSceneIndex == 10 ? Colors.cyan : null,
            onPressed: () => _selectAndLoad(10, MassiveScene()),
            child: const Icon(Icons.flight),
          ),
          const SizedBox(width: 4),

          FloatingActionButton.small(
            heroTag: 'scene_12',
            backgroundColor: _selectedSceneIndex == 12 ? Colors.cyan : null,
            onPressed: () => _selectAndLoad(12, VideoTextureScene_12()),
            child: const Icon(Icons.video_library),
          ),
          separateWidget,
          FloatingActionButton.small(
            heroTag: 'scene_13',
            backgroundColor: _selectedSceneIndex == 13 ? Colors.cyan : null,
            onPressed: () => _selectAndLoad(13, InstancingDemo()),
            child: const Text('Inst', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
          ),
          separateWidget,
          FloatingActionButton.small(
            heroTag: 'scene_14',
            backgroundColor: _selectedSceneIndex == 14 ? Colors.cyan : null,
            onPressed: () => _selectAndLoad(14, GltfDownloadScene_14()),
            child: const Icon(Icons.cloud_download),
          ),
        ],
      ),
    );
  }
}
