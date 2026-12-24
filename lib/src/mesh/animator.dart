import 'dart:math';
import 'dart:typed_data';
import 'package:vector_math/vector_math.dart';
import '../gltf/gltf_document.dart';

class _NodeTransform {
  final Vector3 translation;
  final Quaternion rotation;
  final Vector3 scale;

  _NodeTransform(this.translation, this.rotation, this.scale);

  _NodeTransform clone() => _NodeTransform(translation.clone(), rotation.clone(), scale.clone());
}

/// Handles skeletal animation playback and keyframe interpolation.
class M3Animator {
  final List<GltfAnimation> animations;
  final Map<int, GltfNode> nodes; // target node index to node
  final List<GltfNode>? allNodes; // optional full node list for cloned instances
  final List<int>? rootIndices; // scene roots; null = inferred document roots
  final Map<int, _NodeTransform> _bindTransforms = {};
  int _currentAnimationIndex = 0;
  int get currentAnimationIndex => _currentAnimationIndex;
  double _currentTime = 0.0;
  bool isPlaying = false;
  bool loop = true;
  double playRate = 1.0;

  // Cross-fade support
  int? _prevAnimationIndex;
  double _prevTime = 0.0;
  double _fadeTime = 0.0;
  double _fadeDuration = 0.0;
  bool get isFading => _fadeDuration > 0 && _fadeTime < _fadeDuration;

  /// Pose captured when a fade is interrupted by another cross-fade.
  /// The interrupted blend is neither clip's pure pose, so it is kept
  /// as the outgoing pose instead of snapping to the current clip.
  Map<int, _NodeTransform>? _prevPoseSnapshot;

  M3Animator(this.animations, this.nodes, {this.allNodes, this.rootIndices}) {
    for (final entry in nodes.entries) {
      _bindTransforms[entry.key] = _NodeTransform(
        entry.value.translation.clone(),
        entry.value.rotation.clone(),
        entry.value.scale.clone(),
      );
    }
  }

  /// Restores all nodes to their original bind pose.
  void resetPose() {
    for (final entry in nodes.entries) {
      final bind = _bindTransforms[entry.key];
      if (bind != null) {
        entry.value.translation.setFrom(bind.translation);
        entry.value.rotation.setFrom(bind.rotation);
        entry.value.scale.setFrom(bind.scale);
      }
    }
    _updateHierarchy();
  }

  /// Stops playback, clears fade states, and resets nodes to the bind pose.
  void stop() {
    isPlaying = false;
    _currentAnimationIndex = -1;
    _prevAnimationIndex = null;
    _prevPoseSnapshot = null;
    _fadeDuration = 0.0;
    resetPose();
  }

  /// Copies playback state (clip, time, playing, loop, rate) from
  /// [other]. Used by mesh cloning so `animator.play(0)` before
  /// `addMesh` keeps playing on the entity's clone.
  void copyStateFrom(M3Animator other) {
    _currentAnimationIndex = other._currentAnimationIndex;
    _currentTime = other._currentTime;
    isPlaying = other.isPlaying;
    loop = other.loop;
    playRate = other.playRate;
  }

  double get currentTime => _currentTime;

  void play(int index) {
    if (index < 0 || index >= animations.length) {
      stop();
      return;
    }
    _currentAnimationIndex = index;
    _currentTime = 0.0;
    isPlaying = true;
    _fadeDuration = 0.0; // Reset fade
    _prevPoseSnapshot = null;
  }

  /// Smoothly transition to another animation over the specified duration.
  /// If [index] is negative (e.g. -1), transitions to the idle bind pose.
  void crossFade(int index, double duration) {
    if (index == _currentAnimationIndex && !isFading) return;
    if (duration <= 0) {
      if (index < 0 || index >= animations.length) {
        stop();
      } else {
        play(index);
      }
      return;
    }

    _prevPoseSnapshot = isFading
        ? {
            for (final entry in nodes.entries)
              entry.key: _NodeTransform(
                entry.value.translation.clone(),
                entry.value.rotation.clone(),
                entry.value.scale.clone(),
              ),
          }
        : null;
    _prevAnimationIndex = _currentAnimationIndex;
    _prevTime = _currentTime;
    _currentAnimationIndex = index;
    _currentTime = 0.0;

    _fadeTime = 0.0;
    _fadeDuration = duration;
    isPlaying = true;
  }

  void update(double deltaTime) {
    if (animations.isEmpty) {
      _updateHierarchy();
      return;
    }

    if (isPlaying) {
      if (isFading && _prevAnimationIndex != null) {
        _fadeTime += deltaTime;
        final blendWeight = (_fadeTime / _fadeDuration).clamp(0.0, 1.0);

        // Sample both poses into scratch transforms and blend once.
        // Blending into the node in place would compound frame to
        // frame for channels only one clip animates, making the fade
        // frame-rate dependent; channels missing from a clip fall
        // back to the bind pose in that clip's scratch pose.
        final prevPose = _prevPoseSnapshot ?? _samplePose(_prevAnimationIndex!, _prevTime);
        final currentPose = _samplePose(_currentAnimationIndex, _currentTime);
        _blendPoses(prevPose, currentPose, blendWeight);

        if (_prevPoseSnapshot == null && _isValidIndex(_prevAnimationIndex!)) {
          _prevTime = _advanceTime(animations[_prevAnimationIndex!], _prevTime, deltaTime);
        }
        if (_isValidIndex(_currentAnimationIndex)) {
          _currentTime = _advanceTime(animations[_currentAnimationIndex], _currentTime, deltaTime);
        } else if (!isFading) {
          isPlaying = false;
        }
        // _advanceTime stops playback when a non-looping clip ends;
        // that must not freeze a fade still in progress.
        if (isFading) isPlaying = true;

        if (!isFading) {
          _prevAnimationIndex = null;
          _prevPoseSnapshot = null;
        }
      } else if (_isValidIndex(_currentAnimationIndex)) {
        _updateAnimation(_currentAnimationIndex, _currentTime);
        _currentTime = _advanceTime(animations[_currentAnimationIndex], _currentTime, deltaTime);
      } else {
        _applyBindPose();
        isPlaying = false;
      }
    }

    _updateHierarchy();
  }

  void _applyBindPose() {
    for (final entry in nodes.entries) {
      final bind = _bindTransforms[entry.key];
      if (bind == null) continue;
      entry.value.translation.setFrom(bind.translation);
      entry.value.rotation.setFrom(bind.rotation);
      entry.value.scale.setFrom(bind.scale);
    }
  }

  bool _isValidIndex(int index) => index >= 0 && index < animations.length;

  /// Samples a clip's pose at [time] into scratch transforms,
  /// starting from the bind pose so channels the clip doesn't
  /// animate hold their bind values. An invalid [index] (e.g. -1)
  /// yields the bind pose.
  Map<int, _NodeTransform> _samplePose(int index, double time) {
    final pose = {for (final entry in _bindTransforms.entries) entry.key: entry.value.clone()};
    if (!_isValidIndex(index)) return pose;
    final anim = animations[index];
    for (final channel in anim.channels) {
      if (channel.targetNodeIndex == null) continue;
      final transform = pose[channel.targetNodeIndex!];
      if (transform == null) continue;
      _applySampler(transform, anim.samplers[channel.samplerIndex], channel.targetPath, time);
    }
    return pose;
  }

  /// Writes `lerp(prev, current, weight)` into the nodes.
  void _blendPoses(Map<int, _NodeTransform> prev, Map<int, _NodeTransform> current, double weight) {
    for (final entry in nodes.entries) {
      final a = prev[entry.key];
      final b = current[entry.key];
      if (a == null || b == null) continue;
      final node = entry.value;
      node.translation.setValues(
        a.translation.x + (b.translation.x - a.translation.x) * weight,
        a.translation.y + (b.translation.y - a.translation.y) * weight,
        a.translation.z + (b.translation.z - a.translation.z) * weight,
      );
      node.rotation.setFrom(_slerp(a.rotation, b.rotation, weight));
      node.rotation.normalize();
      node.scale.setValues(
        a.scale.x + (b.scale.x - a.scale.x) * weight,
        a.scale.y + (b.scale.y - a.scale.y) * weight,
        a.scale.z + (b.scale.z - a.scale.z) * weight,
      );
    }
  }

  double _advanceTime(GltfAnimation anim, double time, double deltaTime) {
    double newTime = time + deltaTime * playRate;

    // Get max duration
    double maxTime = 0;
    for (final sampler in anim.samplers) {
      final inputs = sampler.getInputs();
      if (inputs.isNotEmpty && inputs.last > maxTime) {
        maxTime = inputs.last;
      }
    }

    if (newTime > maxTime) {
      if (loop) {
        newTime %= maxTime;
      } else {
        newTime = maxTime;
        isPlaying = false;
      }
    }
    return newTime;
  }

  void _updateAnimation(int index, double time) {
    final anim = animations[index];
    // Apply channels
    for (final channel in anim.channels) {
      if (channel.targetNodeIndex == null) continue;
      final node = nodes[channel.targetNodeIndex!];
      if (node == null) continue;

      final sampler = anim.samplers[channel.samplerIndex];
      // Wrap the node's own vectors so sampling writes in place.
      _applySampler(_NodeTransform(node.translation, node.rotation, node.scale), sampler, channel.targetPath, time);
    }
  }

  void _updateHierarchy() {
    if (nodes.isEmpty) return;
    final doc = nodes.values.first.document;
    final identity = Matrix4.identity();
    for (final rootIndex in rootIndices ?? doc.rootNodes) {
      final rootNode = allNodes != null ? allNodes![rootIndex] : doc.nodes[rootIndex];
      rootNode.computeWorldMatrix(identity, allNodes);
    }
  }

  void _applySampler(_NodeTransform node, GltfAnimationSampler sampler, String path, double time) {
    final times = sampler.getInputs();
    final values = sampler.getOutputs();

    if (times.isEmpty) return;

    // Find keyframe interval
    int prevIndex = 0;
    int nextIndex = 0;
    for (int i = 0; i < times.length - 1; i++) {
      if (time >= times[i] && time <= times[i + 1]) {
        prevIndex = i;
        nextIndex = i + 1;
        break;
      }
    }

    // If time is beyond last keyframe
    if (time >= times.last) {
      prevIndex = nextIndex = times.length - 1;
    }

    double t = 0.0;
    if (prevIndex != nextIndex) {
      t = (time - times[prevIndex]) / (times[nextIndex] - times[prevIndex]);
    }

    if (path == 'translation') {
      final v1 = _getVector3(values, prevIndex);
      final v2 = _getVector3(values, nextIndex);
      node.translation.setValues(v1.x + (v2.x - v1.x) * t, v1.y + (v2.y - v1.y) * t, v1.z + (v2.z - v1.z) * t);
    } else if (path == 'rotation') {
      final q1 = _getQuaternion(values, prevIndex);
      final q2 = _getQuaternion(values, nextIndex);
      // Manual Slerp for keyframes
      node.rotation.setFrom(_slerp(q1, q2, t));
      node.rotation.normalize();
    } else if (path == 'scale') {
      final v1 = _getVector3(values, prevIndex);
      final v2 = _getVector3(values, nextIndex);
      node.scale.setValues(v1.x + (v2.x - v1.x) * t, v1.y + (v2.y - v1.y) * t, v1.z + (v2.z - v1.z) * t);
    }
  }

  Quaternion _slerp(Quaternion q1, Quaternion q2, double t) {
    double dot = q1.x * q2.x + q1.y * q2.y + q1.z * q2.z + q1.w * q2.w;

    double factor2 = 1.0;
    if (dot < 0.0) {
      factor2 = -1.0;
      dot = -dot;
    }

    if (dot > 0.9995) {
      // NLerp
      return Quaternion(
        q1.x + (q2.x * factor2 - q1.x) * t,
        q1.y + (q2.y * factor2 - q1.y) * t,
        q1.z + (q2.z * factor2 - q1.z) * t,
        q1.w + (q2.w * factor2 - q1.w) * t,
      );
    } else {
      double angle = acos(dot);
      double sinTotal = sin(angle);
      double ratioA = sin((1 - t) * angle) / sinTotal;
      double ratioB = (sin(t * angle) / sinTotal) * factor2;
      return Quaternion(
        q1.x * ratioA + q2.x * ratioB,
        q1.y * ratioA + q2.y * ratioB,
        q1.z * ratioA + q2.z * ratioB,
        q1.w * ratioA + q2.w * ratioB,
      );
    }
  }

  Vector3 _getVector3(Float32List list, int index) {
    return Vector3(list[index * 3], list[index * 3 + 1], list[index * 3 + 2]);
  }

  Quaternion _getQuaternion(Float32List list, int index) {
    return Quaternion(list[index * 4], list[index * 4 + 1], list[index * 4 + 2], list[index * 4 + 3]);
  }
}
