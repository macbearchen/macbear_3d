/// Macbear 3D advanced / renderer-internal API.
///
/// Opt-in entrypoint for power users who need the renderer
/// internals that the main `macbear_3d.dart` entrypoint
/// intentionally hides: framebuffers, render queue/targets,
/// passes, program manager, uniform/instance buffers.
///
/// These types are **not** covered by the main API's stability
/// expectations — they may change between minor versions.
/// Importing this file is the explicit opt-in to that risk:
///
/// ```dart
/// import 'package:macbear_3d/advanced.dart';
/// ```
library;

export 'macbear_3d.dart';
export 'src/program/program_manager.dart';
export 'src/renderer/framebuffer.dart';
export 'src/renderer/instance_buffer.dart';
export 'src/renderer/render_context.dart';
export 'src/renderer/render_queue.dart';
export 'src/renderer/render_target.dart';
export 'src/renderer/uniform_buffer.dart';
export 'src/renderer/passes/bloom_pass.dart';
export 'src/renderer/passes/dof_pass.dart';
export 'src/renderer/passes/scene_pass.dart';
