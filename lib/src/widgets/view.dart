import 'dart:async';
import 'package:material_ui/material_ui.dart';

// Macbear3D engine
import '../m3_internal.dart';

/// Hosts the Macbear 3D engine surface.
///
/// Parameters are optional; the parameterless form keeps the
/// singleton-driven flow (set scenes via `M3AppEngine.instance`).
/// With [scene], the view activates that scene after engine init
/// and switches whenever the widget rebuilds with a different one.
class M3View extends StatefulWidget {
  const M3View({super.key, this.scene, this.onReady});

  /// Scene to activate once the engine is ready. Changing it on
  /// rebuild switches scenes (transactionally, via setScene).
  final M3Scene? scene;

  /// Called once after engine init completes and [scene] (if any)
  /// is active.
  final VoidCallback? onReady;

  @override
  State<M3View> createState() => _M3ViewState();
}

class _M3ViewState extends State<M3View> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      initAppEngine();
    });
  }

  Future<void> initAppEngine() async {
    // wait for context ready
    if (!context.mounted) return;
    final engine = M3AppEngine.instance;
    double dpr = MediaQuery.of(context).devicePixelRatio;
    dpr = engine.renderEngine.options.getDpr(dpr);

    final size = await _getValidSize(context);
    final screenW = size.width.toInt();
    final screenH = size.height.toInt();
    M3Log.i('M3View', 'initState addPostFrameCallback ($mounted) ($screenW x $screenH) dpr: $dpr');

    // 1. Complete GL init first, then create the ticker.
    await engine.initApp(width: screenW, height: screenH, dpr: dpr);

    // 2. Ticker to update and render (owned by this view; released via unmount())
    engine.ticker = createTicker(engine.updateRender);

    // The view may have left the tree during the async init above; if so,
    // dispose() has already run unmount() and there is nothing to resume.
    if (!mounted) return;

    setState(() {
      engine.remount();
      engine.resume();
      M3Log.s('M3View', 'setState after initAppEngine');
    });

    final scene = widget.scene;
    if (scene != null && !identical(engine.activeScene, scene)) {
      await engine.setScene(scene);
    }
    if (mounted) widget.onReady?.call();
  }

  @override
  void didUpdateWidget(M3View oldWidget) {
    super.didUpdateWidget(oldWidget);
    final scene = widget.scene;
    if (scene != null && !identical(scene, oldWidget.scene)) {
      M3AppEngine.instance.setScene(scene);
    }
  }

  /// 核心邏輯：在 Android 上不斷檢查直到尺寸就緒
  Future<Size> _getValidSize(BuildContext context) async {
    Size size = MediaQuery.of(context).size;

    // 如果尺寸為 0，代表 Android Surface 尚未準備好，等待下一幀
    while (size.width == 0 || size.height == 0) {
      await Future.delayed(const Duration(milliseconds: 16));
      // 必須重新獲取最新的 MediaQuery
      if (!context.mounted) break;
      size = MediaQuery.of(context).size;
    }
    return size;
  }

  @override
  void dispose() {
    _debounceTimer?.cancel(); // Cancel timer if active
    WidgetsBinding.instance.removeObserver(this);

    // Detach from the (singleton) engine but keep it warm for a later remount.
    // Full GL teardown is an explicit, separate call: M3AppEngine.dispose().
    M3AppEngine.instance.unmount();

    super.dispose();
  }

  @override
  void didChangeMetrics() {
    M3Log.d('M3View', '>>> didChangeMetrics');
    final engine = M3AppEngine.instance;
    engine.pause(); // pause ticker during resize
    _debounceTimer?.cancel(); // Clear existing timer
    _debounceTimer = Timer(const Duration(milliseconds: 300), () async {
      final mq = MediaQuery.of(context);
      final screenW = mq.size.width.toInt();
      final screenH = mq.size.height.toInt();
      final dpr = engine.renderEngine.options.getDpr(mq.devicePixelRatio);
      // context resize after delay
      await engine.onResize(screenW, screenH, dpr);

      setState(() {
        engine.resume();
        M3Log.d('M3View', '<<< setState after didChangeMetrics');
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    // call buildAppWidget once for init app
    final appWidget = M3AppEngine.instance.buildAppWidget();
    return appWidget;
  }
}
