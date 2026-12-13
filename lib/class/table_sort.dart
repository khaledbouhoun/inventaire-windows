import 'package:get/get.dart';

/// Sort key of one table column: a value to compare (String, num, DateTime,
/// bool) or null when the cell is empty. Empty cells always go last.
typedef SortKey<T> = Object? Function(T row);

/// Click-to-sort state of one table (Trier).
///
/// [keys] has one entry per column of the table, in the same order; a null
/// entry means that column cannot be sorted (actions, checkboxes...).
/// Clicking a header cycles: ascending -> descending -> original order.
class TableSort<T> {
  final List<SortKey<T>?> keys;

  /// Called after every change (e.g. to reload a server-paginated list).
  final void Function()? onChanged;

  final RxnInt column = RxnInt();
  final RxBool ascending = true.obs;

  TableSort(this.keys, {this.onChanged, int? initialColumn, bool initialAscending = true}) {
    column.value = initialColumn;
    ascending.value = initialAscending;
  }

  bool canSort(int col) => col >= 0 && col < keys.length && keys[col] != null;

  bool get isActive => column.value != null;

  void toggle(int col) {
    if (!canSort(col)) return;
    if (column.value != col) {
      column.value = col;
      ascending.value = true;
    } else if (ascending.value) {
      ascending.value = false;
    } else {
      column.value = null;
      ascending.value = true;
    }
    onChanged?.call();
  }

  void reset() {
    column.value = null;
    ascending.value = true;
  }

  /// A sorted copy of [rows] (stable: equal rows keep their order). Rows are
  /// returned unchanged when no column is selected. Call it inside the Obx
  /// that builds the table so the table follows header clicks.
  List<T> apply(Iterable<T> rows) {
    final col = column.value;
    final asc = ascending.value;
    final list = rows.toList();
    if (col == null || !canSort(col)) return list;
    final key = keys[col]!;
    final decorated = [for (var i = 0; i < list.length; i++) (i, key(list[i]), list[i])];
    decorated.sort((a, b) {
      final c = compareSortValues(a.$2, b.$2, ascending: asc);
      return c != 0 ? c : a.$1.compareTo(b.$1);
    });
    return [for (final d in decorated) d.$3];
  }
}

/// Compares two cell values. Empty values (null, blank text) are always
/// placed last, whatever the direction.
int compareSortValues(Object? a, Object? b, {bool ascending = true}) {
  final ea = _isEmpty(a), eb = _isEmpty(b);
  if (ea || eb) return ea == eb ? 0 : (ea ? 1 : -1);
  final c = _compare(a!, b!);
  return ascending ? c : -c;
}

bool _isEmpty(Object? v) => v == null || (v is String && v.trim().isEmpty);

int _compare(Object a, Object b) {
  if (a is num && b is num) return a.compareTo(b);
  if (a is DateTime && b is DateTime) return a.compareTo(b);
  if (a is bool && b is bool) return a == b ? 0 : (a ? 1 : -1);
  return compareNatural(a.toString(), b.toString());
}

/// Case- and accent-insensitive text order where digit runs compare as
/// numbers ("P2" before "P10", "Dépôt" next to "Depot").
int compareNatural(String a, String b) {
  final x = _fold(a), y = _fold(b);
  var i = 0, j = 0;
  while (i < x.length && j < y.length) {
    final cx = x.codeUnitAt(i), cy = y.codeUnitAt(j);
    if (_isDigit(cx) && _isDigit(cy)) {
      var ei = i, ej = j;
      while (ei < x.length && _isDigit(x.codeUnitAt(ei))) {
        ei++;
      }
      while (ej < y.length && _isDigit(y.codeUnitAt(ej))) {
        ej++;
      }
      final nx = x.substring(i, ei).replaceFirst(RegExp(r'^0+(?=\d)'), '');
      final ny = y.substring(j, ej).replaceFirst(RegExp(r'^0+(?=\d)'), '');
      if (nx.length != ny.length) return nx.length.compareTo(ny.length);
      final c = nx.compareTo(ny);
      if (c != 0) return c;
      i = ei;
      j = ej;
    } else {
      if (cx != cy) return cx.compareTo(cy);
      i++;
      j++;
    }
  }
  final rest = (x.length - i).compareTo(y.length - j);
  return rest != 0 ? rest : a.compareTo(b);
}

bool _isDigit(int c) => c >= 0x30 && c <= 0x39;

const _accents = {
  'à': 'a', 'â': 'a', 'ä': 'a', 'á': 'a', 'ã': 'a',
  'ç': 'c',
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
  'î': 'i', 'ï': 'i', 'í': 'i', 'ì': 'i',
  'ô': 'o', 'ö': 'o', 'ó': 'o', 'ò': 'o', 'õ': 'o',
  'ù': 'u', 'û': 'u', 'ü': 'u', 'ú': 'u',
  'ÿ': 'y', 'ñ': 'n', 'œ': 'oe', 'æ': 'ae',
};

String _fold(String s) {
  final lower = s.trim().toLowerCase();
  final b = StringBuffer();
  for (final ch in lower.split('')) {
    b.write(_accents[ch] ?? ch);
  }
  return b.toString();
}
