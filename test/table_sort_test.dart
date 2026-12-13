import 'package:flutter_test/flutter_test.dart';
import 'package:invontaire_win/class/table_sort.dart';

void main() {
  group('compareNatural', () {
    test('numbers inside text compare as numbers', () {
      final l = ['P10', 'P2', 'p1']..sort(compareNatural);
      expect(l, ['p1', 'P2', 'P10']);
    });
    test('case and accents are ignored', () {
      final l = ['zèbre', 'Dépôt', 'depot B', 'Abricot']..sort(compareNatural);
      expect(l, ['Abricot', 'Dépôt', 'depot B', 'zèbre']);
    });
  });

  group('TableSort', () {
    final rows = [('b', 2.0, DateTime(2026, 1, 2)), ('a', null, DateTime(2026, 1, 3)), ('c', 1.0, DateTime(2026, 1, 1))];
    TableSort<(String, double?, DateTime)> make() => TableSort([(r) => r.$1, (r) => r.$2, (r) => r.$3, null]);

    test('cycles ascending, descending, original order', () {
      final s = make();
      s.toggle(0);
      expect(s.apply(rows).map((r) => r.$1), ['a', 'b', 'c']);
      s.toggle(0);
      expect(s.apply(rows).map((r) => r.$1), ['c', 'b', 'a']);
      s.toggle(0);
      expect(s.isActive, isFalse);
      expect(s.apply(rows).map((r) => r.$1), ['b', 'a', 'c']);
    });

    test('empty values stay last in both directions', () {
      final s = make()..toggle(1);
      expect(s.apply(rows).map((r) => r.$1), ['c', 'b', 'a']);
      s.toggle(1);
      expect(s.apply(rows).map((r) => r.$1), ['b', 'c', 'a']);
    });

    test('dates sort chronologically and null columns are not sortable', () {
      final s = make()..toggle(2);
      expect(s.apply(rows).map((r) => r.$1), ['c', 'b', 'a']);
      s.toggle(3);
      expect(s.column.value, 2);
    });

    test('changes notify onChanged', () {
      var n = 0;
      final s = TableSort<int>([(x) => x], onChanged: () => n++);
      s.toggle(0);
      s.toggle(0);
      expect(n, 2);
    });
  });
}
