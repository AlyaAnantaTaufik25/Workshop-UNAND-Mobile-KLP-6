import 'package:flutter/material.dart';
import 'package:workshop_peserta/core/widgets/tur_aplikasi.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/data/participant_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/glass.dart';
import '../../../core/utils/id_date.dart';
import '../../../core/widgets/profile_avatar.dart';
import '../../../core/widgets/workshop_widgets.dart';
import '../widgets/catalog_filter.dart';
import '../widgets/workshop_card.dart';
import '../../../core/theme/motion.dart';
import 'package:workshop_peserta/core/widgets/responsive.dart';

/// Beranda peserta — mengikuti halaman Beranda & Cari Workshop di portal web:
/// sapaan, kartu statistik, kotak filter, lalu daftar kartu kegiatan.
class WorkshopListScreen extends ConsumerStatefulWidget {
  const WorkshopListScreen({super.key});
  @override
  ConsumerState<WorkshopListScreen> createState() => _WorkshopListScreenState();
}

class _WorkshopListScreenState extends ConsumerState<WorkshopListScreen> {
  final _search = TextEditingController();
  String _category = 'Semua';
  CatalogFilter _filter = CatalogFilter.none;

  Future<void> _openFilter(List<String> themes) async {
    final next = await showCatalogFilterSheet(context, _filter, themes);
    if (next != null && mounted) setState(() => _filter = next);
  }
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Sorotan: kegiatan terdekat yang masih bisa didaftari, atau yang sedang
  /// berlangsung bila tidak ada.
  static Workshop? _highlight(List<Workshop> workshops) {
    for (final w in workshops) {
      if (w.phase != WorkshopPhase.finished && w.canRegister) return w;
    }
    for (final w in workshops) {
      if (w.phase == WorkshopPhase.ongoing) return w;
    }
    return null;
  }


  static Widget _statGrid(List<Widget> tiles) {
    Widget row(Widget a, Widget b) => IntrinsicHeight(
            child:
                Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: a),
          const SizedBox(width: 10),
          Expanded(child: b),
        ]));
    return Column(children: [
      row(tiles[0], tiles[1]),
      const SizedBox(height: 10),
      row(tiles[2], tiles[3]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(participantStoreProvider);
    final name = (state.profile?.name.trim().isNotEmpty ?? false)
        ? state.profile!.name.trim()
        : 'Peserta';
    final query = _search.text.trim().toLowerCase();
    final categories = [
      'Semua',
      ...{for (final w in state.workshops) w.kind}
    ];
    if (!categories.contains(_category)) _category = 'Semua';
    // Kategori (tema) untuk lembar filter, diurutkan
    final themes = {
      for (final w in state.workshops)
        if (w.theme.trim().isNotEmpty) w.theme.trim()
    }.toList()
      ..sort();
    final today = DateTime.now();
    final results = state.workshops
        .where((w) =>
            (_category == 'Semua' || w.kind == _category) &&
            _filter.matches(w, today) &&
            (w.title.toLowerCase().contains(query) ||
                w.theme.toLowerCase().contains(query) ||
                w.speaker.toLowerCase().contains(query)))
        .toList();
    final filtered = query.isNotEmpty || _category != 'Semua' || _filter.isActive;
    // Rekomendasi dari server, dicocokkan ke data katalog yang sudah dimuat
    final recommended = [
      for (final r in state.recommendations)
        if (state.workshopById(r.workshopId) case final w?)
          if (state.registrationFor(w.id) == null && w.canRegister) (w, r.reason)
    ].take(3).toList();
    final highlight = _highlight(state.workshops);
    final store = ref.read(participantStoreProvider.notifier);
    final registrations = state.registrations.values;
    final registered = registrations
        .where(
            (r) => !r.isWaiting && r.workshop.phase != WorkshopPhase.finished)
        .length;
    final checkIn = registrations.where((r) => r.canCheckIn).length;
    // Kegiatan saya yang sedang berlangsung, atau yang akan datang paling dekat
    final mine = registrations
        .where(
            (r) => !r.isWaiting && r.workshop.phase != WorkshopPhase.finished)
        .toList()
      ..sort((a, b) => a.workshop.phase == b.workshop.phase
          ? 0
          : a.workshop.phase == WorkshopPhase.ongoing
              ? -1
              : 1);
    final nextMine = mine.isEmpty ? null : mine.first;
    final finished = registrations
        .where(
            (r) => !r.isWaiting && r.workshop.phase == WorkshopPhase.finished)
        .length;

    return Scaffold(
        body: Column(children: [
      // Topbar seperti portal web: merek, lonceng notifikasi, avatar
      Container(
          padding: EdgeInsets.fromLTRB(
              18, MediaQuery.paddingOf(context).top + 10, 14, 10),
          decoration: const BoxDecoration(
              color: Color(0xA6FFFFFF),
              border: Border(bottom: BorderSide(color: Color(0xB3FFFFFF)))),
          child: Row(children: [
            const Expanded(
                child: Align(
                    alignment: Alignment.centerLeft,
                    child: UnandBrand(compact: true))),
            IconButton(
                key: turKunciLonceng,
                tooltip: 'Buka notifikasi',
                color: AppColors.text,
                onPressed: () => context.push('/notifications'),
                icon: Badge(
                    isLabelVisible: state.unread > 0,
                    backgroundColor: AppColors.green,
                    label: Text(state.unread > 9 ? '9+' : '${state.unread}',
                        style: const TextStyle(fontSize: 11)),
                    child: const Icon(Icons.notifications_none_rounded,
                        size: 22))),
            const SizedBox(width: 4),
            Semantics(
                label: 'Buka profil',
                button: true,
                child: InkWell(
                    onTap: () => context.go('/profile'),
                    customBorder: const CircleBorder(),
                    child: ProfileAvatar(
                        profile: state.profile, size: 38, fontSize: 12))),
          ])),
      Expanded(
          child: RefreshIndicator(
              onRefresh: store.refresh,
              child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: padTengah(context, const EdgeInsets.fromLTRB(18, 22, 18, 28), maks: lebarDaftar),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _GreetingCard(
                            search: _HeroSearch(
                                controller: _search,
                                onChanged: () => setState(() {})),
                            name: name.split(' ').first,
                            next: nextMine,
                            onOpenNext: nextMine == null
                                ? null
                                : () => context.push(
                                    '/workshops/${nextMine.workshop.id}')),
                        const SizedBox(height: 16),
                        // Kartu statistik 2x2 (.dash-grid-4); tinggi mengikuti isi
                        _statGrid([
                          StatTile(
                              icon: Icons.event_available_outlined,
                              label: 'Workshop terdaftar',
                              value: registered,
                              onTap: () => context.go('/registrations')),
                          StatTile(
                              icon: Icons.fact_check_outlined,
                              label: 'Presensi dibuka',
                              value: checkIn,
                              onTap: () => context.go('/registrations')),
                          StatTile(
                              icon: Icons.check_circle_outline,
                              label: 'Workshop selesai',
                              value: finished,
                              onTap: () => context.go('/registrations')),
                          StatTile(
                              icon: Icons.workspace_premium_outlined,
                              label: 'Sertifikat',
                              value: state.certificates.length,
                              onTap: () => context.go('/certificates')),
                        ]),
                        const SizedBox(height: 18),
                        // Kotak filter (.peserta-filterbar)
                        SurfaceCard(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: Row(
                                          children: categories
                                              .map((c) => Padding(
                                                  padding: const EdgeInsets.only(
                                                      right: 8),
                                                  child: ChoiceChip(
                                                      label: Text(c),
                                                      selected: _category == c,
                                                      showCheckmark: false,
                                                      onSelected: (_) => setState(
                                                          () => _category = c),
                                                      labelStyle: TextStyle(
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: _category == c
                                                              ? Colors.white
                                                              : const Color(
                                                                  0xFF52605A)),
                                                      selectedColor:
                                                          AppColors.primary,
                                                      backgroundColor:
                                                          const Color(0x8CFFFFFF),
                                                      side: BorderSide(
                                                          color:
                                                              _category == c ? AppColors.primary : const Color(0xC7FFFFFF)),
                                                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6))))
                                              .toList())),
                                  const SizedBox(height: 10),
                                  Row(children: [
                                    OutlinedButton.icon(
                                        onPressed: () => _openFilter(themes),
                                        icon: const Icon(Icons.tune_rounded, size: 17),
                                        label: Text(_filter.isActive
                                            ? 'Filter (${_filter.activeCount})'
                                            : 'Filter'),
                                        style: OutlinedButton.styleFrom(
                                            foregroundColor: _filter.isActive
                                                ? AppColors.primary
                                                : const Color(0xFF52605A),
                                            side: BorderSide(
                                                color: _filter.isActive
                                                    ? AppColors.primary
                                                    : const Color(0xFFDDE5E0)),
                                            visualDensity: VisualDensity.compact)),
                                    const SizedBox(width: 10),
                                    Expanded(
                                        child: Text(
                                            _filter.isActive
                                                ? _filter.summary
                                                : 'Kategori, mode, tanggal, kuota',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                                fontSize: 11.5, color: AppColors.muted))),
                                    if (_filter.isActive)
                                      IconButton(
                                          tooltip: 'Hapus filter',
                                          visualDensity: VisualDensity.compact,
                                          onPressed: () => setState(
                                              () => _filter = CatalogFilter.none),
                                          icon: const Icon(Icons.close, size: 18)),
                                  ]),
                                ])),
                        const SizedBox(height: 24),
                        if (state.error != null)
                          LoadErrorBanner(state.error!, onRetry: store.refresh),
                        if (state.loading && !state.loaded)
                          const GlassSkeleton(count: 3),
                        if (!filtered && highlight != null) ...[
                          const SectionHeading('Kegiatan Terdekat',
                              caption: 'Segera diikuti'),
                          WorkshopCard(
                              workshop: highlight,
                              registered:
                                  state.registrationFor(highlight.id) != null,
                              onOpen: () =>
                                  context.push('/workshops/${highlight.id}')),
                          const SizedBox(height: 26),
                        ],
                        if (!filtered && recommended.isNotEmpty) ...[
                          const SectionHeading('Rekomendasi untuk Anda',
                              caption: 'Sesuai minat'),
                          GridResponsif(children: [
                            for (final (w, reason) in recommended)
                              Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _ReasonChip(reason),
                                    const SizedBox(height: 6),
                                    WorkshopCard(
                                        workshop: w,
                                        compact: true,
                                        registered: false,
                                        onOpen: () =>
                                            context.push('/workshops/${w.id}')),
                                  ]),
                          ]),
                          const SizedBox(height: 26),
                        ],
                        SectionHeading(
                            filtered ? 'Hasil Pencarian' : 'Semua Kegiatan',
                            caption: '${results.length} kegiatan'),
                        if (results.isEmpty && state.loaded)
                          AppEmptyState(
                              icon: Icons.search_rounded,
                              title: 'Kegiatan tidak ditemukan',
                              message:
                                  'Coba gunakan kata kunci atau jenis kegiatan yang berbeda.',
                              action: AppButton('Atur Ulang Filter',
                                  secondary: true,
                                  onPressed: () => setState(() {
                                        _search.clear();
                                        _category = 'Semua';
                                        _filter = CatalogFilter.none;
                                      }))),
                        GridResponsif(children: [
                          for (final e in results.indexed)
                            FadeSlideIn(
                                key: ValueKey('w-${e.$2.id}'),
                                index: e.$1,
                                child: WorkshopCard(
                                    workshop: e.$2,
                                    compact: true,
                                    registered: state.registrationFor(e.$2.id) != null,
                                    onOpen: () =>
                                        context.push('/workshops/${e.$2.id}'))),
                        ]),
                      ])))),
    ]));
  }
}

/// Alasan rekomendasi (mis. "Anda pernah mengikuti kegiatan kategori Teknologi")
class _ReasonChip extends StatelessWidget {
  const _ReasonChip(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
          color: const Color(0xFFFFFBEB),
          border: Border.all(color: const Color(0xFFFDE68A)),
          borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.auto_awesome_rounded, size: 13, color: Color(0xFFB45309)),
        const SizedBox(width: 5),
        Flexible(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF92400E)))),
      ]));
}

/// Kartu sapaan hijau: nama, tanggal hari ini, dan kegiatan saya berikutnya
/// Kolom pencarian putih di dalam hero (mengendalikan daftar kegiatan di bawahnya)
class _HeroSearch extends StatelessWidget {
  const _HeroSearch({required this.controller, required this.onChanged});
  final TextEditingController controller;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) => TextField(
      controller: controller,
      onChanged: (_) => onChanged(),
      style: const TextStyle(fontSize: 13.5, color: AppColors.text),
      decoration: InputDecoration(
          filled: true,
          fillColor: Colors.white,
          hintText: 'Cari workshop, seminar, atau kuliah umum',
          prefixIcon: const Icon(Icons.search_rounded, size: 19),
          suffixIcon: controller.text.isNotEmpty
              ? IconButton(
                  tooltip: 'Hapus pencarian',
                  onPressed: () {
                    controller.clear();
                    onChanged();
                  },
                  icon: const Icon(Icons.close, size: 17))
              : null,
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide:
                  const BorderSide(color: Color(0xFFBFE6CC), width: 2))));
}

/// Motif titik-titik halus di latar hero (sama dengan web)
/// Motif banner Humas (sama dengan web): garis diagonal tipis + cahaya emas di sudut kanan bawah
class _DotsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = const Color(0x0DFFFFFF)
      ..strokeWidth = 2;
    for (double x = -size.height; x < size.width; x += 22) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), line);
    }
    final corner = Offset(size.width, size.height);
    final radius = size.longestSide * .55;
    canvas.drawCircle(
        corner,
        radius,
        Paint()
          ..shader = const RadialGradient(colors: [Color(0x59D4AF37), Color(0x00D4AF37)])
              .createShader(Rect.fromCircle(center: corner, radius: radius)));
    // Kilau kaca di bagian atas
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x33FFFFFF), Color(0x0AFFFFFF), Color(0x00FFFFFF)],
                  stops: [0, .38, .6])
              .createShader(Offset.zero & size));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _GreetingCard extends StatelessWidget {
  const _GreetingCard(
      {required this.name, this.next, this.onOpenNext, this.search});
  final String name;
  final Registration? next;
  final VoidCallback? onOpenNext;
  final Widget? search;

  @override
  Widget build(BuildContext context) {
    final ongoing = next?.workshop.phase == WorkshopPhase.ongoing;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
          gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF0B3A1F),
                Color(0xFF14532D),
                Color(0xFF1F7A43)
              ]),
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(
                color: Color(0x3314532D), offset: Offset(0, 12), blurRadius: 26)
          ]),
      child: CustomPaint(
        painter: _DotsPainter(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                      color: Colors.white.withAlpha(40),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white.withAlpha(64))),
                  child: const Icon(Icons.school_outlined,
                      color: Colors.white, size: 19)),
              const SizedBox(width: 10),
              const Expanded(
                  child: Text('RUANG BELAJAR PESERTA',
                      style: TextStyle(
                          fontSize: 10.5,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFDCF1E3)))),
            ]),
            const SizedBox(height: 12),
            Text(IdDate.long(DateTime.now()),
                style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFBFE6CC))),
            const SizedBox(height: 4),
            Text('Halo, $name',
                style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.3,
                    color: Colors.white)),
            const SizedBox(height: 4),
            const Text(
                'Temukan workshop, seminar, dan pelatihan Universitas Andalas yang sesuai minat Anda.',
                style: TextStyle(
                    fontSize: 12.5, height: 1.45, color: Color(0xFFDCF1E3))),
            if (search != null) ...[
              const SizedBox(height: 14),
              search!,
            ],
            if (next != null) ...[
              const SizedBox(height: 14),
              Material(
                color: Colors.white.withAlpha(30),
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: onOpenNext,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                    child: Row(children: [
                      Icon(
                          ongoing
                              ? Icons.play_circle_outline
                              : Icons.event_outlined,
                          color: Colors.white,
                          size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(
                                ongoing
                                    ? 'SEDANG BERLANGSUNG'
                                    : 'KEGIATAN BERIKUTNYA',
                                style: const TextStyle(
                                    fontSize: 9.5,
                                    letterSpacing: .5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFFBFE6CC))),
                            const SizedBox(height: 2),
                            Text(next!.workshop.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white)),
                            Text(next!.workshop.shortDate,
                                style: const TextStyle(
                                    fontSize: 11, color: Color(0xFFDCF1E3))),
                          ])),
                      const Icon(Icons.chevron_right_rounded,
                          color: Colors.white),
                    ]),
                  ),
                ),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}
