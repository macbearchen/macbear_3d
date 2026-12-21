import 'dart:js_interop';

import 'package:web/web.dart' as web;
import '../../m3_internal.dart';

bool isPlatformAndroid() => false;
bool isPlatformIOS() => false;
bool isPlatformMacOS() => false;
bool isPlatformWindows() => false;

String getPlatformName() {
  return 'Browser';
}

/// Mock flag for web consistency.
bool useAngleAndroid = true;

/// True when the user explicitly set PlatformInfo.useAngle;
/// auto-detection must not overwrite an explicit choice.
bool useAngleOverridden = false;

void initPlatformImpl() {}

// Cached probe contexts: browsers cap the number of live WebGL contexts
// (~8-16), so capability/GPU queries must reuse one context instead of
// creating a new canvas + context on every call. The probe result is
// cached even when null, so unsupported browsers are not re-probed.
web.WebGLRenderingContext? _cachedWebGL;
bool _webGLProbed = false;
web.WebGL2RenderingContext? _cachedWebGL2;
bool _webGL2Probed = false;

web.WebGLRenderingContext? getWebGL() {
  if (!_webGLProbed) {
    _webGLProbed = true;
    final canvas = web.document.createElement('canvas') as web.HTMLCanvasElement;
    // Try WebGL 2 first
    _cachedWebGL = canvas.getContext('webgl2') as web.WebGLRenderingContext?;
    _cachedWebGL ??= canvas.getContext('webgl') as web.WebGLRenderingContext?;
  }
  return _cachedWebGL;
}

web.WebGL2RenderingContext? getWebGL2() {
  if (!_webGL2Probed) {
    _webGL2Probed = true;
    final canvas = web.document.createElement('canvas') as web.HTMLCanvasElement;
    _cachedWebGL2 = canvas.getContext('webgl2') as web.WebGL2RenderingContext?;
  }
  return _cachedWebGL2;
}

Int32List getGLCapability(int param, {int count = 1}) {
  final gl = getWebGL2();
  if (gl == null) return Int32List.fromList([-1]);

  final JSAny? val = gl.getParameter(param);

  if (val == null) {
    M3Log.e('WebGL', 'getParameter(0x${param.toRadixString(16)}) returned null');
    return Int32List.fromList([-1]);
  }

  // 陣列型查詢(例如 GL_VIEWPORT、GL_MAX_VIEWPORT_DIMS)回傳 Int32Array
  if (val.isA<JSInt32Array>()) {
    return (val as JSInt32Array).toDart;
  }

  // 單一數值型查詢(大多數 MAX_XXX)回傳 JS number
  if (val.isA<JSNumber>()) {
    final intVal = (val as JSNumber).toDartInt;
    return Int32List.fromList([intVal]);
  }

  // boolean 型查詢(某些 pname 回傳 bool,例如 GL_DEPTH_WRITEMASK)
  if (val.isA<JSBoolean>()) {
    final boolVal = (val as JSBoolean).toDart;
    return Int32List.fromList([boolVal ? 1 : 0]);
  }

  M3Log.e('WebGL', 'Unexpected getParameter type for 0x${param.toRadixString(16)}: $val');
  return Int32List.fromList([-1]);
}

void getGLExtensions() {
  final gl = getWebGL2();
  if (gl == null) return;

  final extensions = gl.getSupportedExtensions();
  if (extensions != null) {
    M3Log.i('PlatformInfo', 'Supported WebGL Extensions:');
    for (var i = 0; i < extensions.length; i++) {
      M3Log.i('PlatformInfo', '${extensions[i]}');
    }
  }
}

void getEGLExtensions() {
  M3Log.w('PlatformInfo', 'EGL info not available on Web (using WebGL)');
}

GraphicsInfo getGpuInfo() {
  final gl = getWebGL2();
  if (gl == null) {
    return const GraphicsInfo(vendor: 'Unknown', renderer: 'Unknown', version: 'Unknown', shadingVersion: 'Unknown');
  }

  String vendor = gl.getParameter(web.WebGLRenderingContext.VENDOR)?.toString() ?? 'Unknown';
  String renderer = gl.getParameter(web.WebGLRenderingContext.RENDERER)?.toString() ?? 'Unknown';
  String version = gl.getParameter(web.WebGLRenderingContext.VERSION)?.toString() ?? 'Unknown';
  String shadingVersion = gl.getParameter(web.WebGLRenderingContext.SHADING_LANGUAGE_VERSION)?.toString() ?? 'Unknown';

  // Try to get unmasked vendor and renderer if extension is available
  final extension = gl.getExtension('WEBGL_debug_renderer_info') as web.WEBGL_debug_renderer_info?;
  if (extension != null) {
    // UNMASKED_VENDOR_WEBGL = 0x9245 (37445)
    // UNMASKED_RENDERER_WEBGL = 0x9246 (37446)
    final unmaskedVendor = gl.getParameter(web.WEBGL_debug_renderer_info.UNMASKED_VENDOR_WEBGL);
    final unmaskedRenderer = gl.getParameter(web.WEBGL_debug_renderer_info.UNMASKED_RENDERER_WEBGL);
    if (unmaskedVendor != null) vendor = unmaskedVendor.toString();
    if (unmaskedRenderer != null) renderer = unmaskedRenderer.toString();
  }

  return GraphicsInfo(vendor: vendor, renderer: renderer, version: version, shadingVersion: shadingVersion);
}

/// ANGLE web: API directly from GLES lib via FFI.
class M3AngleNative {
  static int getUniformBlockIndex(Program program, String blockName) {
    // The program object belongs to the engine's context; querying a
    // separate probe context cannot resolve its uniform blocks.
    final gl = M3AppEngine.instance.renderEngine.gl.gl.gl as web.WebGL2RenderingContext?;
    if (gl == null) return -1;
    final webProgram = program.id as web.WebGLProgram;
    return gl.getUniformBlockIndex(webProgram, blockName);
  }

  static void vertexAttribIPointer(int index, int size, int type, int stride, int offset) {
    final webGl = M3AppEngine.instance.renderEngine.gl.gl.gl as web.WebGL2RenderingContext?;
    webGl?.vertexAttribIPointer(index, size, type, stride, offset);
  }

  static void vertexAttribI4ui(int index, int x, int y, int z, int w) {
    final webGl = M3AppEngine.instance.renderEngine.gl.gl.gl as web.WebGL2RenderingContext?;
    webGl?.vertexAttribI4ui(index, x, y, z, w);
  }
}
