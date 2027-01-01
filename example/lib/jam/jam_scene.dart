import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:macbear_3d/macbear_3d.dart';
import 'package:rapier_physics/rapier_physics.dart';
import 'package:vector_math/vector_math.dart';

/// Pure game-rule state, kept separate from rendering/physics so it can be
/// unit-tested without a GPU or a native physics library.
class JamGameState {
  static const int crateCount = 6;
  static const double goalMinX = 4.0;
  static const double goalMaxAbsY = 3.0;

  int cratesInGoal = 0;
  double elapsedSeconds = 0;
  bool get won => cratesInGoal >= crateCount;

  static bool isInGoal(Vector3 position) =>
      position.x >= goalMinX &&
      position.y.abs() <= goalMaxAbsY &&
      position.z < 2.0;

  void reset() {
    cratesInGoal = 0;
    elapsedSeconds = 0;
  }
}

class _BodyBinding {
  _BodyBinding(this.entity, this.body, this.initialPosition);
  final M3Entity entity;
  final RigidBody body;
  final Vector3 initialPosition;

  void sync() {
    entity.position.setFrom(body.position);
    entity.rotation = body.rotation;
    entity.markDirty();
  }

  void reset() {
    body.setPosition(initialPosition.clone());
    body.setRotation(Quaternion.identity());
    body.setLinearVelocity(Vector3.zero());
    body.setAngularVelocity(Vector3.zero());
    body.wakeUp();
    sync();
  }
}

/// A small playable jam starter: roll the ball, push every crate into the
/// green goal zone. Rendering is Macbear 3D; every moving/colliding object is
/// a Rapier rigid body whose transform is copied to its entity each frame.
///
/// Only APIs present in the published macbear_3d 0.14.1 / rapier_physics
/// 0.8.0 are used, so this also works outside this repo with those versions.
class JamScene extends M3Scene {
  final JamGameState state = JamGameState();
  final ValueNotifier<int> score = ValueNotifier<int>(0);
  final ValueNotifier<bool> won = ValueNotifier<bool>(false);

  /// Held movement keys, written by the Flutter overlay in main_jam.dart.
  /// Values are logical key labels: w/a/s/d and the arrow keys.
  final Set<String> heldKeys = <String>{};
  bool jumpQueued = false;

  final RapierWorld _world = RapierWorld();
  final List<_BodyBinding> _bindings = [];
  final List<_BodyBinding> _crates = [];
  _BodyBinding? _player;
  double _accumulator = 0;
  bool _worldReady = false;

  static const double _fixedStep = 1 / 60;
  static const double _arenaHalf = 8;

  @override
  Future<void> load() async {
    if (isLoaded) return;
    await super.load();

    M3AppEngine.backgroundColor = Vector3(0.05, 0.08, 0.16);
    skybox = M3Skybox(M3Texture.createDefaultIBLCube());
    dirLight.lightViewer.setEuler(pi / 5, -pi / 3, 0, distance: 30);

    // Macbear is Z-up, so gravity points down -Z.
    await _world.init(gravity: Vector3(0, 0, -9.81));
    _world.timestep = _fixedStep;
    _worldReady = true;

    _buildArena();
    _buildGoal();
    _buildPlayer();
    _buildCrates();
    _syncAll();
    _followCamera(1);
  }

  void _buildArena() {
    final groundMaterial = M3Material()
      ..diffuseTexture = M3Texture.createCheckerboard(size: 8);
    final ground = addMesh(
      M3Mesh(
        M3PlaneGeom(_arenaHalf * 2, _arenaHalf * 2),
        material: groundMaterial,
      ),
      Vector3.zero(),
    );
    ground.color = Vector4(0.55, 0.75, 0.55, 1);
    _world.addBox(
      hx: _arenaHalf,
      hy: _arenaHalf,
      hz: 0.5,
      desc: RigidBodyDesc.fixed()..position = Vector3(0, 0, -0.5),
    );

    // Four invisible-but-solid walls (thin boxes just outside the arena),
    // with low visible rails so the boundary reads on screen.
    for (final (pos, half) in <(Vector3, Vector3)>[
      (Vector3(-_arenaHalf - 0.25, 0, 1), Vector3(0.25, _arenaHalf, 1)),
      (Vector3(_arenaHalf + 0.25, 0, 1), Vector3(0.25, _arenaHalf, 1)),
      (Vector3(0, -_arenaHalf - 0.25, 1), Vector3(_arenaHalf, 0.25, 1)),
      (Vector3(0, _arenaHalf + 0.25, 1), Vector3(_arenaHalf, 0.25, 1)),
    ]) {
      _world.addBox(
        hx: half.x,
        hy: half.y,
        hz: half.z,
        desc: RigidBodyDesc.fixed()..position = pos.clone(),
      );
      final rail = addMesh(
        M3Mesh(M3BoxGeom(half.x * 2, half.y * 2, 0.5)),
        Vector3(pos.x, pos.y, 0.25),
      );
      rail.color = Vector4(0.25, 0.3, 0.45, 1);
    }
  }

  void _buildGoal() {
    // Flat green pad marking the goal zone (visual only, no collider).
    final pad = addMesh(
      M3Mesh(M3BoxGeom(4, JamGameState.goalMaxAbsY * 2, 0.08)),
      Vector3(6, 0, 0.04),
    );
    pad.color = Vector4(0.15, 0.85, 0.35, 0.85);
  }

  void _buildPlayer() {
    final start = Vector3(-6, 0, 0.55);
    final entity = addMesh(M3Mesh(M3Resources.unitSphere), start.clone());
    entity.mesh.subMeshes[0].localMatrix.scaleByVector3(Vector3.all(1.1));
    entity.color = Vector4(0.95, 0.35, 0.2, 1);
    final body = _world.addSphere(
      radius: 0.55,
      desc: RigidBodyDesc.dynamic()
        ..position = start.clone()
        ..linearDamping = 0.4
        ..angularDamping = 0.4,
    );
    _player = _BodyBinding(entity, body, start);
    _bindings.add(_player!);
  }

  void _buildCrates() {
    const starts = <(double, double)>[
      (-1, -2),
      (-1, 0),
      (-1, 2),
      (1, -1),
      (1, 1),
      (2.5, 0),
    ];
    const palette = <(double, double, double)>[
      (0.95, 0.75, 0.25),
      (0.3, 0.65, 0.95),
      (0.85, 0.45, 0.85),
      (0.4, 0.85, 0.7),
      (0.95, 0.55, 0.3),
      (0.65, 0.8, 0.35),
    ];
    for (var i = 0; i < starts.length; i++) {
      final start = Vector3(starts[i].$1, starts[i].$2, 0.5);
      final entity = addMesh(M3Mesh(M3Resources.unitCube), start.clone());
      final c = palette[i];
      entity.color = Vector4(c.$1, c.$2, c.$3, 1);
      final body = _world.addBox(
        hx: 0.5,
        hy: 0.5,
        hz: 0.5,
        desc: RigidBodyDesc.dynamic()
          ..position = start.clone()
          ..linearDamping = 0.25
          ..angularDamping = 0.35,
      );
      final binding = _BodyBinding(entity, body, start);
      _crates.add(binding);
      _bindings.add(binding);
    }
  }

  /// Back to the initial state: every body teleports home with zero velocity.
  void restart() {
    if (!_worldReady) return;
    for (final binding in _bindings) {
      binding.reset();
    }
    state.reset();
    score.value = 0;
    won.value = false;
    heldKeys.clear();
    jumpQueued = false;
    _accumulator = 0;
  }

  Vector3 _inputDirection() {
    final dir = Vector3.zero();
    if (heldKeys.contains('w') || heldKeys.contains('arrow up')) dir.y += 1;
    if (heldKeys.contains('s') || heldKeys.contains('arrow down')) dir.y -= 1;
    if (heldKeys.contains('a') || heldKeys.contains('arrow left')) dir.x -= 1;
    if (heldKeys.contains('d') || heldKeys.contains('arrow right')) dir.x += 1;
    if (dir.length2 > 0) dir.normalize();
    return dir;
  }

  void _fixedUpdate() {
    final player = _player;
    if (player != null) {
      final dir = _inputDirection();
      if (dir.length2 > 0) {
        // Impulse per fixed step: frame-rate independent rolling push.
        player.body.applyImpulse(dir * 0.22);
        player.body.wakeUp();
      }
      if (jumpQueued) {
        jumpQueued = false;
        if (player.body.position.z < 0.75) {
          player.body.applyImpulse(Vector3(0, 0, 3.2));
        }
      }
    }
    _world.step();
  }

  void _syncAll() {
    for (final binding in _bindings) {
      binding.sync();
    }
  }

  void _followCamera(double blend) {
    final player = _player;
    if (player == null) return;
    final target = player.entity.position.clone();
    final eye = target + Vector3(-9, -11, 11);
    if (blend >= 1) {
      camera.setLookat(eye, target, Vector3(0, 0, 1));
    } else {
      final newTarget = camera.target + (target - camera.target) * blend;
      final newEye = camera.position + (eye - camera.position) * blend;
      camera.setLookat(newEye, newTarget, Vector3(0, 0, 1));
    }
  }

  @override
  void update(double delta) {
    super.update(delta);
    if (!_worldReady) return;

    if (!state.won) state.elapsedSeconds += delta;

    _accumulator += min(delta, 0.1);
    while (_accumulator >= _fixedStep) {
      _fixedUpdate();
      _accumulator -= _fixedStep;
    }
    _syncAll();

    final inGoal = _crates
        .where((c) => JamGameState.isInGoal(c.body.position))
        .length;
    if (inGoal != state.cratesInGoal) {
      state.cratesInGoal = inGoal;
      score.value = inGoal;
      won.value = state.won;
    }

    _followCamera(0.08);
  }

  @override
  void dispose() {
    if (_worldReady) {
      _world.destroy();
      _worldReady = false;
    }
    score.dispose();
    won.dispose();
    super.dispose();
  }
}
