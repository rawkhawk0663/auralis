import 'dart:async';
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/playback/player_surface.dart';

/// Bühne für den offiziellen YouTube-Player.
///
/// Das Player-Fenster gibt es genau einmal (es soll beim Blättern nicht neu
/// laden). Es liegt über der ganzen App und wird an die Stelle geschoben, die
/// gerade einen [PlayerSlot] zeigt (z. B. „Läuft gerade“ oder der grosse
/// Player auf dem Handy). Ohne Platz erscheint es als kleines Fenster unten
/// rechts. YouTube verlangt, dass der Player sichtbar und mindestens
/// 200 × 200 Punkte gross ist, solange ein Titel geladen ist.
class PlayerStage extends StatefulWidget {
  const PlayerStage({super.key, required this.child});
  final Widget child;

  @override
  State<PlayerStage> createState() => _PlayerStageState();
}

class PlayerStageController extends ChangeNotifier {
  final _rects = <Object, Rect>{};
  final _order = <Object>[];

  Rect? get active => _order.isEmpty ? null : _rects[_order.last];

  void report(Object key, Rect r) {
    if (_rects[key] == r && _order.contains(key)) return;
    _rects[key] = r;
    if (!_order.contains(key)) _order.add(key);
    notifyListeners();
  }

  void remove(Object key) {
    if (_rects.remove(key) == null) return;
    _order.remove(key);
    notifyListeners();
  }
}

class PlayerStageScope extends InheritedWidget {
  const PlayerStageScope({super.key, required this.stage, required this.surface, required super.child});
  final PlayerStageController stage;
  final PlayerSurface? surface;

  static PlayerStageScope? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<PlayerStageScope>();

  @override
  bool updateShouldNotify(PlayerStageScope old) => old.surface != surface || old.stage != stage;
}

/// Grösse des kleinen Player-Fensters, wenn kein Platz dafür vorgesehen ist.
const floatingPlayerSize = 200.0;

class _PlayerStageState extends State<PlayerStage> {
  final _stage = PlayerStageController();
  final _viewKey = GlobalKey();
  PlayerSurface? _surface;
  AppServices? _services;
  AppLifecycleListener? _life;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final s = AppScope.of(context);
    _services = s;
    if (s.demo || !PlayerSurface.supported) return;
    final surface = PlayerSurface.create(onMessage: s.player.handle);
    _surface = surface;
    surface.ready.addListener(() {
      if (surface.ready.value) s.player.attachEngine(surface.send);
    });
    unawaited(surface.start());
    if (Platform.isAndroid) {
      // Auf Android läuft der eingebettete Player nur im Vordergrund.
      _life = AppLifecycleListener(onHide: s.player.pauseForBackground);
    }
  }

  @override
  void dispose() {
    final surface = _surface;
    if (surface != null) {
      _services?.player.detachEngine(surface.send);
      surface.dispose();
    }
    _life?.dispose();
    _stage.dispose();
    super.dispose();
  }

  Rect _floating(Size screen, EdgeInsets pad) {
    final desktop = screen.width >= 900;
    final bottom = desktop ? 100.0 + 16 : 80.0 + 64 + 16 + pad.bottom;
    return Rect.fromLTWH(
      screen.width - floatingPlayerSize - 16 - pad.right,
      screen.height - floatingPlayerSize - bottom,
      floatingPlayerSize,
      floatingPlayerSize,
    );
  }

  @override
  Widget build(BuildContext context) {
    final surface = _surface;
    final scoped = PlayerStageScope(stage: _stage, surface: surface, child: widget.child);
    if (surface == null) return scoped;
    final player = AppScope.of(context).player;
    final mq = MediaQuery.of(context);
    return Stack(
      children: [
        Positioned.fill(child: scoped),
        ListenableBuilder(
          listenable: Listenable.merge([player, _stage, surface.signingIn]),
          builder: (context, _) {
            final slot = _stage.active;
            final show = slot != null || player.current != null || surface.signingIn.value;
            final rect = slot ?? _floating(mq.size, mq.padding);
            final floating = slot == null;
            return Positioned.fromRect(
              rect: rect,
              child: Offstage(
                offstage: !show,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: floating ? const [BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 8))] : null,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: KeyedSubtree(key: _viewKey, child: surface.build(context)),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Platzhalter, an dessen Stelle das Player-Fenster erscheint.
/// Ohne eingebetteten Player (Tests, Vorschau) wird [fallback] gezeigt.
class PlayerSlot extends StatefulWidget {
  const PlayerSlot({super.key, required this.size, required this.fallback});
  final Size size;
  final Widget fallback;

  static bool available(BuildContext context) => PlayerStageScope.maybeOf(context)?.surface != null;

  @override
  State<PlayerSlot> createState() => _PlayerSlotState();
}

class _PlayerSlotState extends State<PlayerSlot> {
  final _key = Object();
  PlayerStageController? _stage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stage = PlayerStageScope.maybeOf(context)?.stage;
  }

  @override
  void dispose() {
    _stage?.remove(_key);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stage = _stage;
    final box = SizedBox.fromSize(size: widget.size, child: widget.fallback);
    if (stage == null || PlayerStageScope.maybeOf(context)?.surface == null) return box;
    return _SlotReporter(onRect: (r) => stage.report(_key, r), child: box);
  }
}

/// Meldet nach dem Zeichnen, wo der Platzhalter auf dem Bildschirm liegt.
class _SlotReporter extends SingleChildRenderObjectWidget {
  const _SlotReporter({required this.onRect, super.child});
  final ValueChanged<Rect> onRect;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSlotReporter(onRect);

  @override
  void updateRenderObject(BuildContext context, _RenderSlotReporter renderObject) => renderObject.onRect = onRect;
}

class _RenderSlotReporter extends RenderProxyBox {
  _RenderSlotReporter(this.onRect);
  ValueChanged<Rect> onRect;
  Rect? _last;

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    final r = localToGlobal(Offset.zero) & size;
    if (r == _last) return;
    _last = r;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (attached) onRect(r);
    });
  }
}
