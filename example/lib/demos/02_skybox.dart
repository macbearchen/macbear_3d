// ignore_for_file: file_names
import 'demo_scene.dart';

// ignore: camel_case_types
class SkyboxScene_02 extends DemoScene {
  GraphicsInfo? _gpuInfo;

  late M3ReflectionProbe _probe;
  late M3Entity _center;
  late M3Entity _orbit1;
  late M3Entity _orbit2;
  double orbitAngle = 0.0;

  @override
  Future<void> load() async {
    if (isLoaded) return;
    await super.load();

    _gpuInfo ??= PlatformInfo.getGraphicsInfo();
    PlatformInfo.checkGLExtensions();

    // 02-0: nvlobby cubemap
    skybox = await createCubemapLobby(); // nvlobby cubemap

    // 02-1: reflection probe
    _probe = M3ReflectionProbe(near: 0.2, far: 50.0);
    renderEngine.probes.add(_probe);

    // 02-2: ball geometry
    M3Texture texGrid = M3Texture.createCheckerboard(size: 10);
    final mtrBall = M3Material()
      ..diffuseTexture = texGrid
      ..reflection = 0.4
      ..reflectionCubemap = _probe.cubemapTexture
      ..metallic = 0.8
      ..roughness = 0.1;
    final ballMesh = M3Mesh(M3Resources.unitSphere, material: mtrBall);
    _center = addMesh(ballMesh, Vector3.zero());
    _center.scale = Vector3.all(3);

    // set probe owner
    _probe.setOwner(_center);

    M3Texture texGround = M3Texture.createCheckerboard(
      size: 8,
      lightColor: Vector4(0.65, 0.75, 0.55, 1),
      darkColor: Vector4(0.76, 0.82, 0.62, 1),
    );

    // Apply mirror shader to ground
    const posZ = -5.0;
    // renderEngine.planarReflection.clipPlane.setFromComponents(0, 0, 1, -posZ);
    // renderEngine.planarReflection.setRenderScale(0.3);

    // 02-3: plane geometry
    final geomPlane = M3PlaneGeom(
      100,
      100,
      widthSegments: 100,
      heightSegments: 100,
      uvScale: Vector2.all(10.0),
      onVertex: (x, y) {
        double rad = pi / 6;
        return (cos(x * rad) + sin(y * rad)) * 3;
      },
    );

    final mtrPlane = M3Material()
      ..setMatte()
      // ..planarReflection = renderEngine.planarReflection
      ..diffuseTexture = texGround;
    final meshPlane = M3Mesh(geomPlane, material: mtrPlane);

    final plane = addMesh(meshPlane, Vector3(0, 0, posZ));

    await addWater(100, 100, -1);

    final mtr2 = M3Material();
    // 02-4: orbit around
    final meshCube = createCompoundMesh();
    final meshTorus = M3Mesh(M3TorusGeom(1, 0.33), material: mtr2);

    _orbit1 = addMesh(meshCube, Vector3(5, 2, 1));
    _orbit1
      ..rotation.setEuler(0, pi / 3, 0)
      ..color = Vector4(1.0, 1.0, 0.0, 1.0);

    _orbit2 = addMesh(meshTorus, Vector3(0, 6, 0));
    _orbit2
      ..rotation.setEuler(0, pi / 7, 0)
      ..color = Vector4(1.0, 0.0, 1.0, 1.0);
  }

  @override
  Widget? buildUI(BuildContext context) {
    if (_gpuInfo == null) return null;
    final appEngine = M3AppEngine.instance;
    String appResolution = 'AppSize: ${appEngine.appWidth}x${appEngine.appHeight} @${appEngine.devicePixelRatio}';
    String gpuString = '$appResolution \n${_gpuInfo!.toString()}';
    /*
    final prog = renderEngine.programs.programTexture;
    final index = M3AngleNative.getUniformBlockIndex(prog.program, 'LightBlock');
    final test = M3AngleNative.getUniformBlockIndex(prog.program, 'TestBlock');
    M3Log.h('UBO', 'LightBlock($index), TestBlock($test)');
    gpuString += '\nUBO: LightBlock($index), TestBlock($test)';
*/
    return SafeArea(
      bottom: false,
      child: Container(
        padding: const EdgeInsets.all(8),
        color: Colors.black54,
        child: Text(gpuString, style: const TextStyle(color: Colors.yellow, fontSize: 12)),
      ),
    );
  }

  @override
  void update(double delta) {
    super.update(delta);

    orbitAngle += delta * 0.5;
    _orbit1.position = Vector3(6 * cos(orbitAngle), 5 * sin(orbitAngle), 7 * sin(orbitAngle * 0.3));
    _orbit1.rotation = Quaternion.euler(orbitAngle, 0, orbitAngle);

    _orbit2.position = Vector3(4 * cos(orbitAngle * 0.7), 0, 6 * sin(orbitAngle * 0.7));
    _orbit2.rotation = Quaternion.euler(orbitAngle * 0.5, orbitAngle, 0);

    _center.rotation = Quaternion.euler(orbitAngle * 0.1, orbitAngle * 0.2, orbitAngle * 0.3);
    _center.position = Vector3(1 * cos(orbitAngle), 0, 1 * sin(orbitAngle));
  }
}
