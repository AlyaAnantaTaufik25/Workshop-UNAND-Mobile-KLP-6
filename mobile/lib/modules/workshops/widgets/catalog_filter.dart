import 'package:flutter/material.dart';

import '../../../core/data/participant_models.dart';
import '../../../core/theme/app_theme.dart';

/// Rentang tanggal cepat untuk katalog
enum CatalogDate { any, thisWeek, thisMonth, nextMonth }

extension on CatalogDate {
  String get label => switch (this) {
        CatalogDate.any => 'Semua tanggal',
        CatalogDate.thisWeek => 'Minggu ini',
        CatalogDate.thisMonth => 'Bulan ini',
        CatalogDate.nextMonth => 'Bulan depan',
      };
}

/// Filter katalog (sama dengan portal web): kategori (tema), mode, tanggal, masih ada kuota.
/// Jenis kegiatan tetap memakai chip di atas daftar.
@immutable
class CatalogFilter {
  const CatalogFilter(
      {this.category, this.mode, this.date = CatalogDate.any, this.seatsOnly = false});

  /// Kategori = tema kegiatan (mis. "Riset & Inovasi"); null = semua
  final String? category;

  /// null = semua, selain itu online/offline
  final WorkshopDelivery? mode;
  final CatalogDate date;
  final bool seatsOnly;

  static const none = CatalogFilter();

  int get activeCount =>
      (category != null ? 1 : 0) +
      (mode != null ? 1 : 0) +
      (date != CatalogDate.any ? 1 : 0) +
      (seatsOnly ? 1 : 0);

  bool get isActive => activeCount > 0;

  bool matches(Workshop w, DateTime today) {
    if (category != null && w.theme != category) return false;
    if (mode != null && w.delivery != mode) return false;
    if (seatsOnly && (w.cancelled || !w.hasSeats)) return false;
    if (date != CatalogDate.any) {
      final start = w.startDate;
      final end = w.endDate ?? start;
      if (start == null || end == null) return false;
      final day = DateTime(today.year, today.month, today.day);
      final (from, to) = switch (date) {
        // Senin s.d. Minggu pekan ini
        CatalogDate.thisWeek => (
            day.subtract(Duration(days: day.weekday - 1)),
            day.add(Duration(days: 7 - day.weekday))
          ),
        CatalogDate.thisMonth => (
            DateTime(day.year, day.month, 1),
            DateTime(day.year, day.month + 1, 0)
          ),
        CatalogDate.nextMonth => (
            DateTime(day.year, day.month + 1, 1),
            DateTime(day.year, day.month + 2, 0)
          ),
        CatalogDate.any => (day, day),
      };
      // Kegiatan beririsan dengan rentang
      final s = DateTime(start.year, start.month, start.day);
      final e = DateTime(end.year, end.month, end.day);
      if (e.isBefore(from) || s.isAfter(to)) return false;
    }
    return true;
  }

  /// Ringkasan filter aktif (mis. "Teknologi · Online · Bulan ini")
  String get summary => [
        if (category != null) category!,
        if (mode != null) mode == WorkshopDelivery.online ? 'Online' : 'Offline',
        if (date != CatalogDate.any) date.label,
        if (seatsOnly) 'Masih ada kuota',
      ].join(' · ');
}

/// Tombol "Filter" + lembar pengaturan filter
Future<CatalogFilter?> showCatalogFilterSheet(
    BuildContext context, CatalogFilter current, List<String> categories) {
  return showModalBottomSheet<CatalogFilter>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (_) => _FilterSheet(current: current, categories: categories));
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.current, required this.categories});
  final CatalogFilter current;
  final List<String> categories;
  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String? _category = widget.current.category;
  late WorkshopDelivery? _mode = widget.current.mode;
  late CatalogDate _date = widget.current.date;
  late bool _seats = widget.current.seatsOnly;

  Widget _chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => onTap(),
      labelStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: selected ? Colors.white : const Color(0xFF52605A)),
      selectedColor: AppColors.primary,
      backgroundColor: const Color(0xFFF3F6F4),
      side: BorderSide(color: selected ? AppColors.primary : const Color(0xFFDDE5E0)));

  Widget _title(String text) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(text,
          style: const TextStyle(
              fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.text)));

  @override
  Widget build(BuildContext context) {
    return SafeArea(
        child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: SingleChildScrollView(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                  const Text('Filter kegiatan',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  _title('Kategori'),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    _chip('Semua', _category == null, () => setState(() => _category = null)),
                    for (final c in widget.categories)
                      _chip(c, _category == c, () => setState(() => _category = c)),
                  ]),
                  _title('Mode pelaksanaan'),
                  Wrap(spacing: 8, children: [
                    _chip('Semua', _mode == null, () => setState(() => _mode = null)),
                    _chip('Offline (tatap muka)', _mode == WorkshopDelivery.offline,
                        () => setState(() => _mode = WorkshopDelivery.offline)),
                    _chip('Online (daring)', _mode == WorkshopDelivery.online,
                        () => setState(() => _mode = WorkshopDelivery.online)),
                  ]),
                  _title('Tanggal'),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final d in CatalogDate.values)
                      _chip(d.label, _date == d, () => setState(() => _date = d)),
                  ]),
                  const SizedBox(height: 8),
                  SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      value: _seats,
                      activeThumbColor: AppColors.primary,
                      onChanged: (v) => setState(() => _seats = v),
                      title: const Text('Masih ada kuota',
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                      subtitle: const Text('Sembunyikan kegiatan yang kuotanya sudah penuh',
                          style: TextStyle(fontSize: 11.5))),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                        child: OutlinedButton(
                            onPressed: () => Navigator.pop(context, CatalogFilter.none),
                            child: const Text('Atur ulang'))),
                    const SizedBox(width: 10),
                    Expanded(
                        child: FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                            onPressed: () => Navigator.pop(
                                context,
                                CatalogFilter(
                                    category: _category,
                                    mode: _mode,
                                    date: _date,
                                    seatsOnly: _seats)),
                            child: const Text('Terapkan'))),
                  ]),
                ]))));
  }
}
