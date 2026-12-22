/// Macbear 3D public API.
///
/// Renderer internals (framebuffers, render queue/targets, passes,
/// program manager, uniform/instance buffers) are intentionally not
/// exported here; power users can opt in via
/// `package:macbear_3d/advanced.dart` (no stability guarantee).
library;

export 'src/2d/shape_2d.dart';
export 'src/2d/sprite_2d.dart';
export 'src/2d/text_2d.dart';
export 'src/anim/bvh_animator.dart';
export 'src/anim/bvh_skeleton.dart';
export 'src/engine/app_engine.dart';
export 'src/engine/render_options.dart';
export 'src/engine/resource_manager.dart';
export 'src/engine/resources.dart';
export 'src/geom/geom.dart';
export 'src/geom/terrain/height_field.dart';
export 'src/geom/terrain/terrain_lod.dart';
export 'src/geom/text/ttf_parser.dart';
export 'src/gltf/gltf_document.dart';
export 'src/gltf/gltf_loader.dart';
export 'src/input/touch.dart';
export 'src/mesh/mesh.dart';
export 'src/mesh/instanced_mesh.dart';
export 'src/mesh/mesh_factory.dart';
export 'src/mesh/tiled_plane_mesh.dart';
export 'src/physics/no_physics_engine.dart';
export 'src/physics/physics_engine.dart';
export 'src/physics/physics_system.dart';
export 'src/program/program.dart';
export 'src/reflection/planar_reflection.dart';
export 'src/reflection/reflection_probe.dart';
export 'src/renderer/render_context.dart' show M3FillMode;
export 'src/renderer/render_engine.dart';
export 'src/renderer/shadow_map.dart';
export 'src/renderer/passes/post_process.dart';
export 'src/scene/node.dart';
export 'src/scene/scene.dart';
export 'src/scene/water.dart';
export 'src/texture/external_texture.dart';
export 'src/texture/material.dart';
export 'src/texture/texture.dart';
export 'src/util/constants.dart';
export 'src/util/log.dart';
export 'src/util/noise.dart';
export 'src/util/pixel_diff.dart';
export 'src/util/platform/platform_info.dart';
export 'src/util/utility.dart';
export 'src/widgets/view.dart';
