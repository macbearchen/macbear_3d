import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:macbear_3d/macbear_3d.dart';

import 'jam/jam_scene.dart';

/// Jam starter entry point.
///
/// Run (desktop):  flutter run -t lib/main_jam.dart -d macos   (or windows/linux)
/// Run (web):      flutter run -t lib/main_jam.dart -d chrome
///
/// Controls: WASD / arrow keys roll the ball, Space jumps, R restarts.
/// Push all six crates into the green goal zone.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const JamApp());
}

class JamApp extends StatefulWidget {
  const JamApp({super.key});

  @override
  State<JamApp> createState() => _JamAppState();
}

class _JamAppState extends State<JamApp> {
  final JamScene _scene = JamScene();
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    M3AppEngine.instance.onDidInit = () async {
      await M3AppEngine.instance.setScene(_scene);
    };
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final label = event.logicalKey.keyLabel.toLowerCase();
    if (event is KeyDownEvent) {
      if (label == 'r') {
        _scene.restart();
      } else if (event.logicalKey == LogicalKeyboardKey.space) {
        _scene.jumpQueued = true;
      } else {
        _scene.heldKeys.add(label);
      }
    } else if (event is KeyUpEvent) {
      _scene.heldKeys.remove(label);
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Macbear Jam Starter',
      home: Scaffold(
        body: Focus(
          focusNode: _focusNode,
          autofocus: true,
          onKeyEvent: _onKey,
          child: GestureDetector(
            onTap: _focusNode.requestFocus,
            child: Stack(
              children: [
                const Positioned.fill(child: M3View()),
                Positioned(top: 16, left: 16, child: _Hud(scene: _scene)),
                Positioned(
                  top: 16,
                  right: 16,
                  child: FilledButton.icon(
                    onPressed: _scene.restart,
                    icon: const Icon(Icons.restart_alt),
                    label: const Text('Restart (R)'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Hud extends StatelessWidget {
  const _Hud({required this.scene});
  final JamScene scene;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: ValueListenableBuilder<bool>(
          valueListenable: scene.won,
          builder: (context, won, _) => ValueListenableBuilder<int>(
            valueListenable: scene.score,
            builder: (context, score, _) => Text(
              won
                  ? 'All crates in! Press R to play again.'
                  : 'Crates in goal: $score / ${JamGameState.crateCount}\n'
                        'WASD / arrows: roll   Space: jump   R: restart',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                height: 1.4,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
