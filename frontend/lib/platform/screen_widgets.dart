// What a platform screen draws around (or instead of) the timetable: when it
// last updated, cards, the staff room's substitutions, the off-hours clock,
// and drills on screens that do not show the timetable.
//
// Look: "Clear", dark (lib/themes/design_system.dart, from the shared tokens). Cards are hairline-
// bordered panels on the card colour; headings are serif; status colours keep
// their meaning (amber: cannot confirm, red: emergency or nothing to show).
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../themes/design_system.dart';
import 'display_controller.dart';
import 'display_models.dart';
import 'screen_words.dart';

String _hhmm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// The smallest text on a screen, at 1920 px wide: readable from 3 to 5 metres (SC-A).
const double minScreenText = 28;

/// "Updated 09:12", or, when the screen cannot say it is up to date, "Not updated since 09:12".
/// The calm one is a hairline pill with a green dot; the other is amber with black text (10:1).
class LastUpdatedBadge extends StatelessWidget {
  final DisplayController controller;
  const LastUpdatedBadge({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final at = controller.lastUpdated;
    if (at == null) return const SizedBox.shrink();
    final stale = controller.isStale;
    final w = controller.words;
    return Container(
      key: const ValueKey('last-updated'),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      decoration: BoxDecoration(
        color: stale ? DesignSystem.alertAmber : DesignSystem.card,
        borderRadius: BorderRadius.circular(100),
        border: stale ? null : Border.all(color: DesignSystem.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (stale)
            const Icon(Icons.history_rounded, size: 30, color: DesignSystem.onAlertAmber)
          else
            Container(width: 12, height: 12, decoration: const BoxDecoration(color: DesignSystem.success, shape: BoxShape.circle)),
          const SizedBox(width: 12),
          Text(
            '${w.t(stale ? 'Not updated since' : 'Updated')} ${_hhmm(at)}',
            style: DesignSystem.sans(
              size: minScreenText,
              weight: stale ? FontWeight.w700 : FontWeight.w400,
              color: stale ? DesignSystem.onAlertAmber : DesignSystem.mutedForeground,
            ),
          ),
        ],
      ),
    );
  }
}

/// Cards under the timetable: events, announcements and other modules' cards, and the school's posters.
/// Three cards a page (two at large text), a new page every [pageSeconds]; one poster at a time beside them,
/// each for the feed's poster seconds. Nothing here ever covers a lesson; during a drill the gate shows none of it.
class CardsStrip extends StatefulWidget {
  final List<ScreenCard> cards;
  final Color? colour;
  final DisplayController? controller;
  final List<ScreenPoster> posters;
  final int pageSeconds;
  const CardsStrip({super.key, required this.cards, this.colour, this.controller, this.posters = const [], this.pageSeconds = 12});

  @override
  State<CardsStrip> createState() => _CardsStripState();
}

class _CardsStripState extends State<CardsStrip> {
  Timer? _timer;
  int _page = 0;
  int _poster = 0;
  int _ticks = 0;

  int get _perPage => (widget.controller?.largeText ?? false) ? 2 : 3;
  int get _pages => (widget.cards.length / (_perPage - (widget.posters.isEmpty ? 0 : 1)).clamp(1, 3)).ceil();

  @override
  void initState() {
    super.initState();
    // One tick a second; pages and posters move on their own counts.
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      _ticks++;
      final posterSeconds = widget.controller?.feed?.posterSeconds ?? 15;
      var changed = false;
      if (_pages > 1 && _ticks % widget.pageSeconds == 0) {
        _page = (_page + 1) % _pages;
        changed = true;
      }
      if (widget.posters.length > 1 && _ticks % posterSeconds == 0) {
        _poster = (_poster + 1) % widget.posters.length;
        changed = true;
      }
      if (changed) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final posters = widget.posters;
    final cards = widget.cards;
    if (cards.isEmpty && posters.isEmpty) return const SizedBox.shrink();
    final words = widget.controller?.words ?? ScreenWords.english;
    final slots = (_perPage - (posters.isEmpty ? 0 : 1)).clamp(1, 3);
    final pages = (cards.length / slots).ceil();
    final page = pages == 0 ? 0 : _page % pages;
    final shown = cards.skip(page * slots).take(slots).toList();
    final poster = posters.isEmpty ? null : posters[_poster % posters.length];
    final image = poster == null ? null : widget.controller?.posterImage(poster);
    return Padding(
      key: const ValueKey('cards-strip'),
      padding: const EdgeInsets.fromLTRB(32, 8, 32, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (poster != null && image != null) ...[
                PosterTile(poster: poster, image: image, words: words),
                if (shown.isNotEmpty) const SizedBox(width: 18),
              ],
              for (final c in shown) ...[
                Flexible(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: slots == 1 ? 900 : 640),
                    child: CardTile(card: c, colour: widget.colour, words: words),
                  ),
                ),
                if (c != shown.last) const SizedBox(width: 18),
              ],
            ],
          ),
          if (pages > 1)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                key: const ValueKey('card-pages'),
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < pages; i++)
                    Container(
                      width: 12,
                      height: 12,
                      margin: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(shape: BoxShape.circle, color: i == page ? DesignSystem.primary : DesignSystem.borderStrong),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// One poster: the picture at 16:9, its end date small in the corner, and its title for screen readers.
class PosterTile extends StatelessWidget {
  final ScreenPoster poster;
  final Uint8List image;
  final ScreenWords words;
  final double width;
  const PosterTile({super.key, required this.poster, required this.image, this.words = ScreenWords.english, this.width = 400});

  @override
  Widget build(BuildContext context) {
    final until = poster.endsOn.length >= 10 ? '${int.parse(poster.endsOn.substring(8, 10))} ${_month(int.parse(poster.endsOn.substring(5, 7)))}' : '';
    return Semantics(
      label: poster.title,
      image: true,
      child: Container(
        key: ValueKey('poster-${poster.id}'),
        width: width,
        height: width * 9 / 16,
        clipBehavior: Clip.antiAlias,
        decoration: DesignSystem.cardDecoration(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.memory(image, fit: BoxFit.contain, gaplessPlayback: true, excludeFromSemantics: true),
            if (until.isNotEmpty)
              Positioned(
                right: 10,
                bottom: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(color: DesignSystem.popover.withValues(alpha: 0.92), borderRadius: BorderRadius.circular(6)),
                  child: Text('${words.t('Until')} $until', style: DesignSystem.sans(size: minScreenText, color: DesignSystem.ink)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String _month(int m) => const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][(m - 1).clamp(0, 11)];

/// The running line along the foot of lobby and staff-room screens: one line at a time, the next every [seconds].
class TickerBar extends StatefulWidget {
  final List<ScreenTicker> tickers;
  final Color? colour;
  final int seconds;
  const TickerBar({super.key, required this.tickers, this.colour, this.seconds = 10});

  @override
  State<TickerBar> createState() => _TickerBarState();
}

class _TickerBarState extends State<TickerBar> {
  Timer? _timer;
  int _i = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(Duration(seconds: widget.seconds), (_) {
      if (mounted && widget.tickers.length > 1) setState(() => _i = (_i + 1) % widget.tickers.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.tickers.isEmpty) return const SizedBox.shrink();
    final t = widget.tickers[_i % widget.tickers.length];
    return Container(
      key: const ValueKey('ticker'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 32),
      decoration: BoxDecoration(
        color: DesignSystem.accent,
        border: Border(top: BorderSide(color: DesignSystem.guest(widget.colour) ?? DesignSystem.primary, width: 3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.campaign_rounded, size: 34, color: DesignSystem.accentForeground),
          const SizedBox(width: 16),
          Expanded(
            child: Text(t.text, maxLines: 1, overflow: TextOverflow.ellipsis, style: DesignSystem.sans(size: 32, weight: FontWeight.w700, color: DesignSystem.accentForeground)),
          ),
        ],
      ),
    );
  }
}

/// One card. Events get a date line; every other type is drawn from its labelled lines.
/// A hairline-bordered panel with a 4 px rule down its left edge (the school's colour when it
/// has one, gold otherwise), an eyebrow, a serif title and the lines in sans.
class CardTile extends StatelessWidget {
  final ScreenCard card;
  final Color? colour;
  final ScreenWords words;

  /// Fewer lines and less padding, for lists that must fit a screen's height (the staff room).
  final bool dense;
  const CardTile({super.key, required this.card, this.colour, this.dense = false, this.words = ScreenWords.english});

  @override
  Widget build(BuildContext context) {
    final isEvent = card.type == 'screens.event';
    final title = isEvent ? card.text('title') ?? '' : words.cardHeading(card.type, card.heading);
    final lines = isEvent
        ? card.lines.where((l) => !const {'kind', 'title'}.contains(l.key) && !const {'Kind', 'Title'}.contains(l.label)).toList()
        : card.lines;
    final eyebrow = isEvent ? (card.text('kind') == 'announcement' ? words.t('ANNOUNCEMENT') : words.cardHeading(card.type, card.heading).toUpperCase()) : null;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: DesignSystem.cardDecoration(),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 5, color: DesignSystem.guest(colour) ?? DesignSystem.gold),
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, dense ? 10 : 14, 20, dense ? 10 : 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (eyebrow != null) Text(eyebrow, maxLines: 1, overflow: TextOverflow.ellipsis, style: DesignSystem.eyebrow(size: minScreenText)),
                    Padding(
                      padding: const EdgeInsets.only(top: 2, bottom: 4),
                      child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: DesignSystem.serif(size: 34, height: 1.2)),
                    ),
                    for (final l in lines.take(dense ? 2 : 3))
                      Text(
                        isEvent && (l.key == 'details' || l.label == 'Details') ? l.text : '${words.cardLabel(l.key, l.label)}: ${words.cardText(l.text)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesignSystem.sans(size: minScreenText, height: 1.3),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A drill (or "alert status unavailable") for screens that do not show the
/// timetable screen's own alert banner: the staff room and off hours.
/// Emergency is red with white text, a warning is amber with black text, anything else
/// is a calm info bar; "cannot confirm" is amber. Every pair is over 4.5:1.
class AlertStrip extends StatelessWidget {
  final DisplayController controller;
  const AlertStrip({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final alerts = controller.alerts;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final a in alerts) _alert(a),
        if (controller.alertStatusUnknown)
          Container(
            width: double.infinity,
            // Room at both sides, so the text stays centred and clear of the corner badge.
            padding: EdgeInsets.symmetric(vertical: 12, horizontal: DesignSystem.cornerInset(MediaQuery.sizeOf(context).width)),
            color: DesignSystem.alertAmber,
            child: Text(
              controller.words.t('Alert status unavailable: this screen cannot reach the school server. Follow staff instructions.'),
              textAlign: TextAlign.center,
              style: DesignSystem.sans(size: minScreenText, weight: FontWeight.w700, color: DesignSystem.onAlertAmber, height: 1.25),
            ),
          ),
      ],
    );
  }

  Widget _alert(ScreenAlert a) {
    final emergency = a.severity == 'emergency';
    final warning = a.severity == 'warning';
    final foreground = emergency
        ? DesignSystem.onEmergency
        : warning
        ? DesignSystem.onAlertAmber
        : DesignSystem.ink;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 32),
      decoration: BoxDecoration(
        color: emergency
            ? DesignSystem.emergency
            : warning
            ? DesignSystem.alertAmber
            : DesignSystem.infoSoft,
        border: emergency || warning ? null : const Border(bottom: BorderSide(color: DesignSystem.info, width: 4)),
      ),
      child: Text(
        a.displayMessage,
        textAlign: TextAlign.center,
        style: DesignSystem.sans(size: 32, weight: FontWeight.w700, color: foreground, height: 1.2),
      ),
    );
  }
}

/// Outside the screen's hours: a clock and the school's name, or almost nothing.
class OffHoursScreen extends StatelessWidget {
  final DisplayController controller;
  const OffHoursScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final now = controller.now();
    final dim = controller.feed?.hours.offDisplay == 'dim';
    final school = controller.branding?.schoolName ?? '';
    final s = DesignSystem.scaleFor(MediaQuery.sizeOf(context).width);
    return Scaffold(
      key: const ValueKey('off-hours'),
      // "Almost nothing" stays black, so the panel gives off no light; the clock is the forest night.
      backgroundColor: dim ? Colors.black : DesignSystem.background,
      body: Stack(
        children: [
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _hhmm(now),
                  style: DesignSystem.display(size: (dim ? 48 : 168) * s, color: dim ? DesignSystem.dimText : DesignSystem.ink, height: 1.1),
                ),
                if (!dim && school.isNotEmpty) ...[
                  SizedBox(height: 16 * s),
                  Container(width: DesignSystem.ruleWidth * s, height: DesignSystem.ruleHeight, color: DesignSystem.gold),
                  SizedBox(height: 24 * s),
                  Text(school, style: DesignSystem.serif(size: 40 * s, color: DesignSystem.mutedForeground)),
                ],
              ],
            ),
          ),
          Positioned(top: 0, left: 0, right: 0, child: AlertStrip(controller: controller)),
        ],
      ),
    );
  }
}

/// The staff room: today's substitutions still to come (staff names allowed
/// here, never anything about a student), staff notices and events.
class StaffRoomScreen extends StatelessWidget {
  final DisplayController controller;
  const StaffRoomScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final now = controller.now();
    final cards = controller.cards;
    final subs = cards.where((c) => c.type == 'timetable.substitution').toList();
    final others = cards.where((c) => c.type != 'timetable.substitution').toList();
    final notices = controller.notices;
    final school = controller.branding?.schoolName ?? '';
    final w = controller.words;
    final posters = controller.posters;
    // The layout is drawn for a 1920 x 1000 screen; a smaller one gets the same layout scaled down.
    const s = 1.0;
    final head = DesignSystem.eyebrow(size: minScreenText * s, color: DesignSystem.mutedForeground).copyWith(letterSpacing: 0.4);
    final cell = DesignSystem.sans(size: 30 * s, height: 1.3);
    Widget padded(Widget w) => Padding(padding: EdgeInsets.symmetric(horizontal: 14 * s, vertical: 12 * s), child: w);
    return Scaffold(
      key: const ValueKey('staff-room'),
      backgroundColor: DesignSystem.background,
      body: Stack(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              const designWidth = 1920.0;
              const designHeight = 1000.0;
              final scale = math.min(1.0, math.min(constraints.maxWidth / designWidth, constraints.maxHeight / designHeight));
              return FittedBox(
                fit: BoxFit.contain,
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: constraints.maxWidth / scale,
                  height: constraints.maxHeight / scale,
                  child: Padding(
            padding: EdgeInsets.fromLTRB(40 * s, 48 * s, 40 * s, 32 * s),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            school.isEmpty ? w.t('Staff room') : '$school · ${w.t('Staff room')}',
                            style: DesignSystem.serif(size: 48 * s, height: 1.15, letterSpacing: -0.5 * s),
                          ),
                          SizedBox(height: 12 * s),
                          Container(width: DesignSystem.ruleWidth * s, height: DesignSystem.ruleHeight, color: DesignSystem.gold),
                        ],
                      ),
                    ),
                    LastUpdatedBadge(controller: controller),
                    SizedBox(width: 24 * s),
                    Text(_hhmm(now), style: DesignSystem.display(size: 60 * s, height: 1.1)),
                  ],
                ),
                SizedBox(height: 28 * s),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(w.t("Today's substitutions"), style: DesignSystem.serif(size: 36 * s)),
                            SizedBox(height: 14 * s),
                            if (subs.isEmpty)
                              Text(w.t('No substitutions still to come today.'), style: DesignSystem.sans(size: 30 * s, color: DesignSystem.mutedForeground))
                            else
                              Expanded(
                                child: SingleChildScrollView(
                                  child: Container(
                                    clipBehavior: Clip.antiAlias,
                                    decoration: DesignSystem.cardDecoration(),
                                    child: Table(
                                      columnWidths: const {0: FlexColumnWidth(1.4), 1: FlexColumnWidth(1.4), 2: FlexColumnWidth(1.6), 3: FlexColumnWidth(2), 4: FlexColumnWidth(2), 5: FlexColumnWidth(1.4)},
                                      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                                      border: const TableBorder(horizontalInside: BorderSide(color: DesignSystem.border)),
                                      children: [
                                        TableRow(
                                          decoration: const BoxDecoration(color: DesignSystem.muted),
                                          children: [
                                            padded(Text(w.t('When'), style: head)),
                                            padded(Text(w.t('Class'), style: head)),
                                            padded(Text(w.t('Subject'), style: head)),
                                            padded(Text(w.t('Covered by'), style: head)),
                                            padded(Text(w.t('Instead of'), style: head)),
                                            padded(Text(w.t('Room'), style: head)),
                                          ],
                                        ),
                                        for (final sub in subs)
                                          TableRow(children: [
                                            padded(Text('${(sub.text('startsAt') ?? '').padRight(5).substring(0, 5)} ${sub.text('period') ?? ''}', style: cell)),
                                            padded(Text('${sub.text('className') ?? ''} ${sub.text('section') ?? ''}', style: cell)),
                                            padded(Text(sub.text('subject') ?? '', style: cell)),
                                            padded(Text(sub.text('teacher') ?? '—', style: cell.copyWith(fontWeight: FontWeight.w700, color: DesignSystem.primary))),
                                            padded(Text(sub.text('absentTeacher') ?? '—', style: cell)),
                                            padded(Text(sub.text('room') ?? '', style: cell)),
                                          ]),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      SizedBox(width: 32 * s),
                      Expanded(
                        flex: 2,
                        child: ListView(
                          padding: EdgeInsets.zero,
                          children: [
                            if (posters.isNotEmpty && controller.posterImage(posters.first) != null)
                              Padding(
                                padding: EdgeInsets.only(bottom: 10 * s),
                                child: PosterTile(poster: posters.first, image: controller.posterImage(posters.first)!, words: w, width: 680),
                              ),
                            for (final n in notices.take(3))
                              Padding(
                                padding: EdgeInsets.only(bottom: 10 * s),
                                child: _NoticePanel(notice: n, colour: controller.branding?.primaryColor, scale: s),
                              ),
                            for (final c in others.take(3))
                              Padding(padding: EdgeInsets.only(bottom: 10 * s), child: CardTile(card: c, colour: controller.branding?.primaryColor, dense: true, words: w)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
                ),
              );
            },
          ),
          if (controller.alerts.isEmpty && controller.tickers.isNotEmpty)
            Positioned(left: 0, right: 0, bottom: 0, child: TickerBar(tickers: controller.tickers, colour: controller.branding?.primaryColor)),
          Positioned(top: 0, left: 0, right: 0, child: AlertStrip(controller: controller)),
        ],
      ),
    );
  }
}

/// A staff notice: a hairline-bordered panel with a rule down its left edge, the title in gold.
class _NoticePanel extends StatelessWidget {
  final ScreenNotice notice;
  final Color? colour;
  final double scale;
  const _NoticePanel({required this.notice, required this.colour, required this.scale});

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: DesignSystem.cardDecoration(color: DesignSystem.popover),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: DesignSystem.guest(colour) ?? DesignSystem.gold),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 18 * scale, vertical: 10 * scale),
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: '${notice.title}\n', style: DesignSystem.serif(size: 32 * scale, color: DesignSystem.primary, height: 1.25)),
                    TextSpan(text: notice.body),
                  ]),
                  style: DesignSystem.sans(size: minScreenText * scale, height: 1.35),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
