import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_call.dart';
import '../../core/network/network_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/workshop_widgets.dart';

/// Ulasan kegiatan oleh peserta — opsional, TIDAK menjadi syarat unduh sertifikat.
class WorkshopReview {
  const WorkshopReview(
      {required this.workshopId, required this.rating, this.ratingPemateri, this.komentar = ''});
  final String workshopId;
  final int rating;
  final int? ratingPemateri;
  final String komentar;

  factory WorkshopReview.fromJson(Map<String, dynamic> json) => WorkshopReview(
        workshopId: '${json['workshopId'] ?? ''}',
        rating: (json['rating'] as num?)?.toInt() ?? 0,
        ratingPemateri: (json['ratingPemateri'] as num?)?.toInt(),
        komentar: '${json['komentar'] ?? ''}',
      );
}

class MyReviews {
  const MyReviews({this.reviews = const {}, this.eligible = const {}});
  final Map<String, WorkshopReview> reviews;
  final Set<String> eligible;

  factory MyReviews.fromJson(Map<String, dynamic> json) => MyReviews(
        reviews: {
          for (final r in jsonList(json['reviews']).map((e) => WorkshopReview.fromJson(jsonMap(e))))
            r.workshopId: r
        },
        eligible: jsonList(json['eligible']).map((e) => '$e').toSet(),
      );
}

class ReviewApiService {
  ReviewApiService(this._dio);
  final Dio _dio;

  Future<MyReviews> myReviews() =>
      apiCall(() => _dio.get('/feedback/reviews/my'), (d) => MyReviews.fromJson(jsonMap(d)));

  Future<WorkshopReview> save(String workshopId,
          {required int rating, int? ratingPemateri, String komentar = ''}) =>
      apiCall(
          () => _dio.put('/feedback/reviews/${Uri.encodeComponent(workshopId)}',
              data: {'rating': rating, 'ratingPemateri': ratingPemateri, 'komentar': komentar}),
          (d) => WorkshopReview.fromJson(jsonMap(d)));
}

final reviewApiProvider =
    Provider<ReviewApiService>((ref) => ReviewApiService(ref.watch(dioClientProvider).dio));

/// Ulasan saya & kegiatan yang boleh diulas (dimuat ulang setelah menyimpan)
final myReviewsProvider = FutureProvider.autoDispose<MyReviews>(
    (ref) => ref.watch(reviewApiProvider).myReviews());

/// Tombol ulasan di kartu "Kegiatan Saya" (hanya muncul bila kegiatan boleh diulas)
class ReviewButton extends ConsumerWidget {
  const ReviewButton({super.key, required this.workshopId, required this.title, this.speaker = ''});
  final String workshopId, title, speaker;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(myReviewsProvider).valueOrNull;
    if (data == null || !data.eligible.contains(workshopId)) return const SizedBox.shrink();
    final review = data.reviews[workshopId];
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: AppButton(review == null ? 'Beri Ulasan' : 'Ulasan Anda · ${review.rating}★',
          secondary: true,
          compact: true,
          icon: review == null ? Icons.star_outline_rounded : Icons.star_rounded,
          onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: const Color(0xF7FFFFFF),
              shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
              builder: (_) => ReviewSheet(
                  workshopId: workshopId, title: title, speaker: speaker, review: review))),
    );
  }
}

class ReviewSheet extends ConsumerStatefulWidget {
  const ReviewSheet(
      {super.key, required this.workshopId, required this.title, this.speaker = '', this.review});
  final String workshopId, title, speaker;
  final WorkshopReview? review;
  @override
  ConsumerState<ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends ConsumerState<ReviewSheet> {
  static const _label = ['', 'Sangat kurang', 'Kurang', 'Cukup', 'Baik', 'Sangat baik'];
  late int _rating = widget.review?.rating ?? 0;
  late int? _pemateri = widget.review?.ratingPemateri;
  late final TextEditingController _komentar =
      TextEditingController(text: widget.review?.komentar ?? '');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _komentar.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_rating == 0) {
      setState(() => _error = 'Pilih penilaian bintang untuk kegiatan ini.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(reviewApiProvider).save(widget.workshopId,
          rating: _rating, ratingPemateri: _pemateri, komentar: _komentar.text.trim());
      ref.invalidate(myReviewsProvider);
      if (!mounted) return;
      Navigator.pop(context);
      showMessage(context, 'Terima kasih! Ulasan Anda tersimpan.');
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _stars(int value, ValueChanged<int> onTap, {double size = 36, String semantic = 'kegiatan'}) =>
      Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
        for (var i = 1; i <= 5; i++)
          Semantics(
            button: true,
            selected: value == i,
            label: '$i bintang untuk $semantic',
            excludeSemantics: true,
            child: IconButton(
                onPressed: _busy ? null : () => onTap(i),
                visualDensity: VisualDensity.compact,
                iconSize: size,
                icon: Icon(i <= value ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: i <= value ? const Color(0xFFE0A80F) : const Color(0xFFB9C3BD))),
          ),
        const SizedBox(width: 4),
        Text(value == 0 ? 'Pilih bintang' : _label[value],
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.muted)),
      ]);

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(widget.review == null ? 'Beri ulasan kegiatan' : 'Ubah ulasan',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.heading)),
            const SizedBox(height: 4),
            Text(widget.title, style: const TextStyle(fontSize: 13, color: AppColors.text)),
            const SizedBox(height: 4),
            const Text('Opsional — tidak memengaruhi sertifikat Anda.',
                style: TextStyle(fontSize: 11.5, color: AppColors.muted)),
            const SizedBox(height: 16),
            const Text('Penilaian kegiatan', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            _stars(_rating, (v) => setState(() {
                  _rating = v;
                  _error = null;
                })),
            if (widget.speaker.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Penilaian pemateri (${widget.speaker}) · opsional',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              _stars(_pemateri ?? 0, (v) => setState(() => _pemateri = _pemateri == v ? null : v),
                  size: 30, semantic: 'pemateri'),
            ],
            const SizedBox(height: 10),
            TextField(
                controller: _komentar,
                maxLength: 1000,
                maxLines: 4,
                minLines: 3,
                enabled: !_busy,
                decoration: const InputDecoration(
                    labelText: 'Kesan & saran (opsional)',
                    hintText: 'Apa yang paling bermanfaat? Apa yang perlu ditingkatkan?')),
            if (_error != null) ...[InfoNote(_error!, warning: true), const SizedBox(height: 10)],
            AppButton(_busy ? 'Menyimpan…' : widget.review == null ? 'Kirim Ulasan' : 'Simpan Perubahan',
                onPressed: _busy ? null : _save),
          ]),
        ),
      );
}
