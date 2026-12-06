import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/report_item_model.dart';

/// Kamus awal dikosongkan; semua kategori dikelola dinamis via Firestore `categories`.
const List<String> kDefaultCategoryDictionary = [];

/// Normalizes a raw category string into clean Title Case (max 20 chars).
/// Preserves short uppercase acronyms like "HP" or "KTM".
String normalizeCategoryLabel(String raw) {
  final cleaned = raw
      .replaceAll(RegExp(r'[^a-zA-Z0-9\s]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (cleaned.isEmpty) return '';
  final capped = cleaned.length > 20 ? cleaned.substring(0, 20).trim() : cleaned;
  final words = capped.split(' ');
  return words.map((w) {
    if (w.isEmpty) return '';
    if (w.length <= 3 && w == w.toUpperCase()) return w;
    final lower = w.toLowerCase();
    if (lower == 'hp' || lower == 'ktm') return lower.toUpperCase();
    return lower[0].toUpperCase() + lower.substring(1);
  }).join(' ');
}

/// Builds a Firestore-safe lowercase slug from a category label.
String categorySlug(String label) {
  return normalizeCategoryLabel(label)
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), '_');
}

int _levenshtein(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  final prev = List<int>.generate(b.length + 1, (i) => i);
  final curr = List<int>.filled(b.length + 1, 0);
  for (var i = 1; i <= a.length; i++) {
    curr[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      curr[j] = [
        curr[j - 1] + 1,
        prev[j] + 1,
        prev[j - 1] + cost,
      ].reduce((x, y) => x < y ? x : y);
    }
    for (var j = 0; j <= b.length; j++) {
      prev[j] = curr[j];
    }
  }
  return prev[b.length];
}

/// Resolves [input] against [knownCategories] when user presses Enter:
/// 1. Exact case-insensitive match
/// 2. Prefix match
/// 3. Fuzzy typo match (Levenshtein distance <= 2 for words >= 4 chars)
/// Falls back to [normalizeCategoryLabel] if truly new.
String resolveCategoryOnEnter(String input, List<String> knownCategories) {
  final normalized = normalizeCategoryLabel(input);
  if (normalized.isEmpty) return '';
  final lower = normalized.toLowerCase();

  for (final cat in knownCategories) {
    if (cat.toLowerCase() == lower) return cat;
  }

  for (final cat in knownCategories) {
    if (cat.toLowerCase().startsWith(lower)) return cat;
  }

  if (lower.length >= 4) {
    String? bestMatch;
    var bestDist = 3;
    for (final cat in knownCategories) {
      final dist = _levenshtein(lower, cat.toLowerCase());
      if (dist <= 2 && dist < bestDist) {
        bestDist = dist;
        bestMatch = cat;
      }
    }
    if (bestMatch != null) return bestMatch;
  }

  return normalized;
}

/// Builds a compact, sorted filter list from [activeReports]:
/// `['Semua', ...top N active categories, 'Lainnya']` (max 8 chips total).
List<String> buildTopActiveCategories(
  List<ReportItemModel> activeReports, {
  int maxDynamic = 6,
}) {
  final counts = <String, int>{};
  final displayMap = <String, String>{};

  for (final report in activeReports) {
    if (report.isCompleted) continue;
    final label = normalizeCategoryLabel(report.category);
    if (label.isEmpty || label.toLowerCase() == 'lainnya') continue;
    final key = label.toLowerCase();
    counts[key] = (counts[key] ?? 0) + 1;
    displayMap.putIfAbsent(key, () => label);
  }

  final sortedKeys = counts.keys.toList()
    ..sort((a, b) => (counts[b] ?? 0).compareTo(counts[a] ?? 0));

  final top = sortedKeys
      .take(maxDynamic)
      .map((k) => displayMap[k]!)
      .toList();

  return ['Semua', ...top, 'Lainnya'];
}

class CategoryItem {
  final String slug;
  final String label;
  final int count;

  const CategoryItem({
    required this.slug,
    required this.label,
    required this.count,
  });
}

/// Layanan kategori dinamis online di Firestore (`categories/{slug}`).
class CategoryService {
  CategoryService._();

  static final _collection =
      FirebaseFirestore.instance.collection('categories');

  static Stream<List<CategoryItem>> getCategoriesStream() {
    return _collection
        .orderBy('count', descending: true)
        .limit(50)
        .snapshots()
        .map((snap) {
      return snap.docs
          .map((doc) {
            final data = doc.data();
            final label = (data['label'] ?? '').toString().trim();
            final slug = (data['slug'] ?? doc.id).toString().trim();
            final rawCount = data['count'];
            final count = rawCount is int
                ? rawCount
                : int.tryParse(rawCount?.toString() ?? '') ?? 0;
            return CategoryItem(slug: slug, label: label, count: count);
          })
          .where((c) => c.label.isNotEmpty)
          .toList();
    });
  }

  static Future<void> incrementCategory(String rawLabel) async {
    final label = normalizeCategoryLabel(rawLabel);
    if (label.length < 2) return;
    final slug = categorySlug(label);
    if (slug.isEmpty) return;
    try {
      await _collection.doc(slug).set({
        'slug': slug,
        'label': label,
        'count': FieldValue.increment(1),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {
      // Abaikan error jaringan agar publish laporan tetap berjalan
    }
  }
}
