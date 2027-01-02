// ignore_for_file: file_names
import 'demo_scene.dart';
import 'gltf_models_data.dart';

// ignore: camel_case_types
class GltfDownloadScene_14 extends DemoScene {
  M3Entity? _modelEntity;
  double _downloadProgress = 0.0;
  bool _isLoading = false;
  bool _hasError = false;
  String _statusMessage = 'Select a model to download';
  int _totalBytes = 0;
  // int _selectedIndex = 36; // Default to Compare Alpha Coverage (index 36)
  int _selectedIndex = 50; // test glTF
  double _baseScale = 1.0;
  double _userScale = 1.0;
  double _rotYDeg = 90.0; // Rotation Y in degrees (0 ~ 360)
  int _animIndex = -1;
  final List<({M3PointLight light, int nodeIndex, double? baseRange})> _gltfLights = [];

  // Notifier to trigger Flutter widget rebuilds during download streaming
  final ValueNotifier<int> _uiNotifier = ValueNotifier<int>(0);

  void _notifyUI() {
    _uiNotifier.value++;
  }

  @override
  Future<void> load() async {
    if (isLoaded) return;
    await super.load();

    M3AppEngine.backgroundColor = Vector3(0.12, 0.14, 0.18);
    camera.setEuler(pi * 0.45, -pi / 6, 0, distance: 8.0);

    skybox = await createCubemapLobby();

    final meshPlane = M3Mesh(M3PlaneGeom(16, 10, uvScale: Vector2(4, 2.5)), material: M3Material());
    addMesh(meshPlane, Vector3(0, 0, -3));

    // Trigger initial model download asynchronously after scene load completes
    // so the scene UI is immediately rendered and visible on screen
    Future.microtask(() {
      _loadModel(kGltfSampleModels[_selectedIndex]);
    });
  }

  void _selectModel(int newIndex) {
    if (_isLoading || kGltfSampleModels.isEmpty) return;
    final count = kGltfSampleModels.length;
    final wrapped = (newIndex % count + count) % count;
    if (wrapped == _selectedIndex) return;
    _selectedIndex = wrapped;
    _loadModel(kGltfSampleModels[_selectedIndex]);
  }

  Future<void> _loadModel(GltfSampleModel model) async {
    if (_isLoading) return;

    // Remove previous model and its lights if they exist
    _clearGltfLights();
    if (_modelEntity != null) {
      removeEntity(_modelEntity!);
      _modelEntity = null;
    }

    _isLoading = true;
    _hasError = false;
    _statusMessage = 'Downloading ${model.name}...';
    _downloadProgress = 0.0;
    _totalBytes = 0;
    _notifyUI();

    try {
      final mesh = await M3Mesh.load(
        model.url,
        onProgress: (received, total) {
          _totalBytes = total;
          if (total > 0) {
            _downloadProgress = received / total;
            final percent = (_downloadProgress * 100).toStringAsFixed(1);
            final recKb = (received / 1024).toStringAsFixed(0);
            final totKb = (total / 1024).toStringAsFixed(0);
            _statusMessage = 'Downloading: $percent% ($recKb KB / $totKb KB)';
          } else {
            final recKb = (received / 1024).toStringAsFixed(0);
            _statusMessage = 'Downloading: $recKb KB';
          }
          _notifyUI();
        },
      );

      _statusMessage = mesh.lights.isEmpty
          ? '${model.name} loaded successfully'
          : '${model.name} loaded (${mesh.lights.length} lights)';
      _isLoading = false;
      _downloadProgress = 1.0;

      // Add model entity to scene
      final entity = addMesh(mesh, Vector3.zero());
      entity.rotation.setEuler(0, _rotYDeg * pi / 180, 0);

      _modelEntity = entity;
      if (entity.mesh.animator != null && entity.mesh.animator!.animations.isNotEmpty) {
        _animIndex = 0;
        entity.mesh.animator!.play(0);
      } else {
        _animIndex = -1;
        entity.mesh.animator?.stop();
      }
      // Auto-fit camera / entity scaling based on combined world bounding
      // (includes mesh.initMatrix and each subMesh.localMatrix, e.g. ToyCar's 0.0001 node scale)
      entity.updateBounds();
      double maxRadius = entity.worldBounding.sphere.radius;
      if (maxRadius <= 1e-6) {
        final ext = entity.worldBounding.aabb.max - entity.worldBounding.aabb.min;
        maxRadius = ext.length * 0.5;
      }

      if (maxRadius > 1e-6) {
        // Target model radius ~ 1.2
        _baseScale = 1.2 / maxRadius;
      } else {
        _baseScale = 1.0;
      }
      entity.scale = Vector3.all(_baseScale * _userScale);
      _loadGltfLights(entity, mesh);
      _notifyUI();
    } catch (e) {
      _isLoading = false;
      _hasError = true;
      final unsupportedMatch = RegExp(
        r'Unsupported glTF extension\(s\) required by "[^"]+": ([^.]+)\.',
      ).firstMatch(e.toString());
      if (unsupportedMatch != null) {
        _statusMessage = '${model.name}\nUnsupported: ${unsupportedMatch.group(1)}';
      } else {
        _statusMessage = '${model.name}\nFailed: $e';
      }
      M3Log.e('GltfDownloadScene_14', 'Error loading model: $e');
      _notifyUI();
    }
  }

  @override
  void update(double delta) {
    super.update(delta);
    // Slowly rotate the active model
    // double sec = totalTime;
    final quatRot = Quaternion.euler(0, pi / 2, 0);

    if (_modelEntity != null) {
      _modelEntity!.rotation = quatRot * Quaternion.axisAngle(Vector3(0, 1, 0), _rotYDeg * pi / 180);
      _syncGltfLights();
    }
  }

  void _clearGltfLights() {
    for (final entry in _gltfLights) {
      entry.light.parent = null;
    }
    _gltfLights.clear();
    pointLights.clear();
    spotLights.clear();
    dirLight.color = Vector3.all(1.0);
  }

  void _loadGltfLights(M3Entity entity, M3Mesh mesh) {
    for (final gltfLight in mesh.lights) {
      final def = gltfLight.definition;
      final pos = Vector3.zero();
      final rot = Quaternion.identity();
      final scl = Vector3.zero();
      gltfLight.localMatrix.decompose(pos, rot, scl);

      switch (def.type) {
        case GltfLightType.point:
          final light = M3PointLight()
            ..parent = entity
            ..position = pos
            ..rotation = rot
            ..color = def.color.clone()
            ..intensity = def.intensity;
          pointLights.add(light);
          _gltfLights.add((light: light, nodeIndex: gltfLight.nodeIndex, baseRange: def.range));
        case GltfLightType.spot:
          final light = M3SpotLight()
            ..parent = entity
            ..position = pos
            ..rotation = rot
            ..color = def.color.clone()
            ..intensity = def.intensity
            ..innerAngle = degrees(def.innerConeAngle)
            ..outerAngle = degrees(def.outerConeAngle);
          spotLights.add(light);
          _gltfLights.add((light: light, nodeIndex: gltfLight.nodeIndex, baseRange: def.range));
        case GltfLightType.directional:
          dirLight.color = def.color.clone();
          final worldRot = entity.rotation * rot;
          final dir = worldRot.rotated(Vector3(0, 0, -1)).normalized();
          dirLight.lightViewer.setLookat(-dir * 25.0, Vector3.zero(), Vector3(0, 1, 0));
      }
    }
    _updateLightRanges();
  }

  void _updateLightRanges() {
    final totalScale = _baseScale * _userScale;
    for (final entry in _gltfLights) {
      final base = entry.baseRange;
      if (base != null && base > 0) {
        entry.light.range = base * totalScale;
      } else {
        // glTF omits range to mean infinite; use a generous world-space radius scaled by userScale.
        entry.light.range = max(20.0, sqrt(entry.light.intensity) * 2.0) * _userScale;
      }
      if (entry.light is M3SpotLight) {
        (entry.light as M3SpotLight).updateLightViewer();
      }
    }
  }

  void _syncGltfLights() {
    if (_gltfLights.isEmpty || _modelEntity == null) return;
    final nodes = _modelEntity!.mesh.nodes;
    final hasAnimator = _modelEntity!.mesh.animator != null;
    for (final entry in _gltfLights) {
      if (hasAnimator && nodes != null && entry.nodeIndex < nodes.length) {
        final pos = Vector3.zero();
        final rot = Quaternion.identity();
        final scl = Vector3.zero();
        nodes[entry.nodeIndex].worldMatrix.decompose(pos, rot, scl);
        entry.light.position = pos;
        entry.light.rotation = rot;
      }
      if (entry.light is M3SpotLight) {
        (entry.light as M3SpotLight).updateLightViewer();
      }
    }
  }

  @override
  Widget? buildUI(BuildContext context) {
    return Positioned(
      top: 12,
      left: 12,
      child: SafeArea(
        child: ValueListenableBuilder<int>(
          valueListenable: _uiNotifier,
          builder: (context, value, child) {
            return Container(
              width: min(MediaQuery.of(context).size.width - 24, 380),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.black87,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white12),
                boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 10, offset: Offset(0, 4))],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Model Selector Dropdown Header
                  Row(
                    children: [
                      const Icon(Icons.view_in_ar, color: Colors.cyanAccent, size: 20),
                      const SizedBox(width: 8),
                      const Text(
                        'glTF Model:',
                        style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.chevron_left),
                        color: Colors.cyanAccent,
                        disabledColor: Colors.white24,
                        iconSize: 20,
                        padding: const EdgeInsets.all(4),
                        constraints: const BoxConstraints(),
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Previous model',
                        onPressed: _isLoading ? null : () => _selectModel(_selectedIndex - 1),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(8)),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<int>(
                              value: _selectedIndex,
                              isExpanded: true,
                              dropdownColor: const Color(0xFF1E222B),
                              icon: const Icon(Icons.arrow_drop_down, color: Colors.cyanAccent),
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              items: List.generate(
                                kGltfSampleModels.length,
                                (index) => DropdownMenuItem<int>(
                                  value: index,
                                  child: Text(
                                    '$index. ${kGltfSampleModels[index].name}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              onChanged: _isLoading
                                  ? null
                                  : (int? newIndex) {
                                      if (newIndex != null) {
                                        _selectModel(newIndex);
                                      }
                                    },
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        icon: const Icon(Icons.chevron_right),
                        color: Colors.cyanAccent,
                        disabledColor: Colors.white24,
                        iconSize: 20,
                        padding: const EdgeInsets.all(4),
                        constraints: const BoxConstraints(),
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Next model',
                        onPressed: _isLoading ? null : () => _selectModel(_selectedIndex + 1),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Status message with icon
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        _isLoading
                            ? Icons.cloud_download
                            : (_hasError ? Icons.error_outline : Icons.check_circle_outline),
                        color: _isLoading ? Colors.cyanAccent : (_hasError ? Colors.redAccent : Colors.greenAccent),
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _statusMessage,
                          style: TextStyle(
                            color: _hasError ? Colors.redAccent : Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),

                  // Progress bar
                  if (_isLoading) ...[
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: _totalBytes > 0 ? _downloadProgress : null,
                        minHeight: 5,
                        backgroundColor: Colors.white24,
                        valueColor: const AlwaysStoppedAnimation<Color>(Colors.cyanAccent),
                      ),
                    ),
                  ],

                  // Scale Slider (0.1 ~ 10)
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.photo_size_select_small, color: Colors.cyanAccent, size: 18),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 75,
                        child: Text(
                          'Scale: ${_userScale.toStringAsFixed(2)}x',
                          style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w500),
                        ),
                      ),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 3,
                            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                            overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                            activeTrackColor: Colors.cyanAccent,
                            inactiveTrackColor: Colors.white24,
                            thumbColor: Colors.cyanAccent,
                          ),
                          child: Slider(
                            value: _userScale.clamp(0.1, 10.0),
                            min: 0.1,
                            max: 10.0,
                            onChanged: (val) {
                              _userScale = val;
                              if (_modelEntity != null) {
                                _modelEntity!.scale = Vector3.all(_baseScale * _userScale);
                                _updateLightRanges();
                              }
                              _notifyUI();
                            },
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Rotate Y Slider (0 ~ 360)
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.rotate_right, color: Colors.cyanAccent, size: 18),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 75,
                        child: Text(
                          'Rot Y: ${_rotYDeg.toStringAsFixed(0)}°',
                          style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w500),
                        ),
                      ),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 3,
                            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                            overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                            activeTrackColor: Colors.cyanAccent,
                            inactiveTrackColor: Colors.white24,
                            thumbColor: Colors.cyanAccent,
                          ),
                          child: Slider(
                            value: _rotYDeg.clamp(0.0, 360.0),
                            min: 0.0,
                            max: 360.0,
                            onChanged: (val) {
                              _rotYDeg = val;
                              if (_modelEntity != null) {
                                _modelEntity!.rotation.setEuler(0, _rotYDeg * pi / 180, 0);
                              }
                              _notifyUI();
                            },
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Animation Selector Dropdown (if model has animations)
                  if (_modelEntity?.mesh.animator != null && _modelEntity!.mesh.animator!.animations.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.animation, color: Colors.cyanAccent, size: 18),
                        const SizedBox(width: 8),
                        const SizedBox(
                          width: 75,
                          child: Text(
                            'Anim:',
                            style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w500),
                          ),
                        ),
                        Expanded(
                          child: Container(
                            height: 32,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(8)),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<int>(
                                value: _animIndex < _modelEntity!.mesh.animator!.animations.length ? _animIndex : -1,
                                isExpanded: true,
                                dropdownColor: const Color(0xFF1E222B),
                                icon: const Icon(Icons.arrow_drop_down, color: Colors.cyanAccent, size: 20),
                                style: const TextStyle(color: Colors.white, fontSize: 12),
                                items: [
                                  const DropdownMenuItem<int>(
                                    value: -1,
                                    child: Text('None (Idle pose)', style: TextStyle(fontStyle: FontStyle.italic)),
                                  ),
                                  ...List.generate(_modelEntity!.mesh.animator!.animations.length, (index) {
                                    final anim = _modelEntity!.mesh.animator!.animations[index];
                                    final title = anim.name.isNotEmpty ? anim.name : 'Animation #$index';
                                    return DropdownMenuItem<int>(
                                      value: index,
                                      child: Text(title, overflow: TextOverflow.ellipsis),
                                    );
                                  }),
                                ],
                                onChanged: (int? newIndex) {
                                  if (newIndex != null) {
                                    _animIndex = newIndex;
                                    _modelEntity!.mesh.animator?.crossFade(newIndex, 0.3);
                                    _notifyUI();
                                  }
                                },
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
