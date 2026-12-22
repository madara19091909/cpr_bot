import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'design.dart';
import 'events.dart';
import 'kit.dart';
import 'rally_art.dart';
import 'rally_model.dart';

class TeamPoster extends StatefulWidget {
  final RallyRound round;
  final int stamp;
  const TeamPoster(this.round, this.stamp, {super.key});
  @override
  State<TeamPoster> createState() => _PosterState();
}

class _PosterState extends State<TeamPoster> {
  final key = GlobalKey();
  bool busy = false;
  bool square = false;
  String result = '';
  Future<void> export() async {
    if (busy) return;
    setState(() {
      busy = true;
      result = '';
    });
    ui.Image? picture;
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final layer =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      picture = await layer.toImage(pixelRatio: 3);
      final data = await picture.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('png');
      picture.dispose();
      picture = null;
      if (!mounted) return;
      const phone = MethodChannel('com.damarcr.damarccrr/phone');
      final ok = await phone.invokeMethod<bool>('saveTeamPoster', {
        'bytes': data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        ),
        'round': widget.round.id,
      });
      result =
          ok == true ? 'تم حفظ الصورة بالمكان اللي اخترته.' : 'ألغيت الحفظ.';
    } on MissingPluginException {
      result = 'تحتاج تثبّت نسخة أندرويد الجديدة حتى تحفظ الصورة.';
    } catch (_) {
      result = 'تعذّر حفظ الصورة. تأكد من مساحة الجهاز وجرّب ثانية.';
    } finally {
      picture?.dispose();
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) => ListView(
    padding: inset,
    children: [
      const Text(
        'صورة من آخر لقطة فتحتها، بدون أسماء أو إحداثيات. اختَر المقاس ومكان الحفظ.',
        style: soft,
      ),
      gap,
      Align(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: ClipRRect(
            borderRadius: radius,
            child: FittedBox(
              fit: BoxFit.contain,
              child: RepaintBoundary(
                key: key,
                child: MediaQuery(
                  data: MediaQuery.of(
                    c,
                  ).copyWith(textScaler: TextScaler.noScaling),
                  child: PosterCanvas(
                    widget.round,
                    widget.stamp,
                    square: square,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      gap,
      Wrap(
        alignment: WrapAlignment.center,
        runSpacing: 6,
        spacing: 10,
        children: [
          for (final option in [false, true])
            ChoiceChip(
              label: Text(option ? 'مربّع  1×1' : 'عمودي  4×5'),
              selected: square == option,
              onSelected:
                  busy
                      ? null
                      : (_) => setState(() {
                        square = option;
                        result = '';
                      }),
            ),
        ],
      ),
      gap,
      FilledButton.icon(
        onPressed: busy ? null : export,
        icon: const Icon(Icons.file_download_outlined),
        label: Text(busy ? 'جارٍ الحفظ…' : 'حفظ الصورة'),
      ),
      if (result.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(result, style: soft, textAlign: TextAlign.center),
        ),
    ],
  );
}

// The export deliberately only includes public totals, not the ranking or player names.
class PosterCanvas extends StatelessWidget {
  final RallyRound r;
  final bool square;
  final int stamp;
  const PosterCanvas(this.r, this.stamp, {super.key, required this.square});
  @override
  Widget build(BuildContext c) {
    final won = r.phase == 'won';
    return Material(
      color: const Color(0xff111117),
      child: SizedBox(
        width: 360,
        height: square ? 360 : 450,
        child: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: square ? 176 : 221,
              child: ClipRect(
                child: CustomPaint(
                  painter: RallyScene(
                    r.kind,
                    r.percent >= 100
                        ? 3
                        : r.percent >= 66
                        ? 2
                        : r.percent >= 33
                        ? 1
                        : 0,
                  ),
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x7c10101a),
                          Colors.transparent,
                          Color(0x00111117),
                          Color(0xff111117),
                        ],
                        stops: [0, .21, .54, 1],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: square ? 176 : 221,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.transparent, Color(0xdd100e18)],
                    stops: [.24, 1],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 16,
              left: 18,
              right: 18,
              child: Row(
                children: [
                  Text(
                    'تحدّي الفريق  /  ${r.id}',
                    style: const TextStyle(
                      color: white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  const Spacer(),
                  const Text(
                    'DAMAR',
                    style: TextStyle(
                      fontFamily: 'DamarLatin',
                      fontSize: 14,
                      color: white,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 3.4,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: square ? 61 : 78,
              right: 18,
              width: 182,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        won ? Icons.emoji_events : Icons.flag_rounded,
                        color: const Color(0xffffc3ae),
                        size: 18,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        won ? 'فوز جماعي' : phases[r.phase]!,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Color(0xffffd2bb),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    r.plan.name,
                    style: const TextStyle(
                      fontSize: 24,
                      height: 1.65,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    '${r.people} مشارك  •  ${r.done} من 3 أهداف',
                    style: const TextStyle(color: white, fontSize: 12),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 12,
              child: Column(
                children: [
                  Row(
                    children: [
                      const Text(
                        'إنجاز الفريق',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${r.percent}%',
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          fontFamily: 'DamarLatin',
                          color: crimson,
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: square ? 8 : 13),
                  for (int i = 0; i < 3; i++)
                    Padding(
                      padding: EdgeInsets.only(bottom: square ? 7 : 12),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Icon(
                                r.targets[i] == r.counts[i]
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked,
                                size: 15,
                                color:
                                    r.targets[i] == r.counts[i] ? white : muted,
                              ),
                              const SizedBox(width: 7),
                              Text(
                                goals[r.plan.tasks[i]]!.name,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '${r.counts[i]} / ${r.targets[i]}',
                                textDirection: TextDirection.ltr,
                                style: const TextStyle(
                                  fontFamily: 'DamarLatin',
                                  fontSize: 12,
                                  color: white,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          LinearProgressIndicator(
                            minHeight: 4,
                            color:
                                r.targets[i] == r.counts[i] ? white : crimson,
                            backgroundColor: line,
                            value: r.counts[i] / r.targets[i],
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ],
                      ),
                    ),
                  Divider(height: square ? 12 : 21),
                  Row(
                    children: [
                      const Text('وقت اللقطة', style: soft),
                      const Spacer(),
                      Text(
                        dateTimeLabel(stamp),
                        textDirection: TextDirection.ltr,
                        style: soft.copyWith(
                          fontFamily: 'DamarLatin',
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
