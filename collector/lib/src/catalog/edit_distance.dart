/// Optimal string alignment distance (a swap of two neighbours counts
/// one), or [limit] + 1 once it is known to be more than [limit].
int editDistance(String a, String b, {int limit = 2}) {
  if ((a.length - b.length).abs() > limit) return limit + 1;
  var before = List<int>.filled(b.length + 1, 0);
  var row = List<int>.generate(b.length + 1, (j) => j);
  for (var i = 1; i <= a.length; i++) {
    final next = List<int>.filled(b.length + 1, 0)..[0] = i;
    var best = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      var d = [
        row[j] + 1,
        next[j - 1] + 1,
        row[j - 1] + cost,
      ].reduce((x, y) => x < y ? x : y);
      if (i > 1 &&
          j > 1 &&
          a[i - 1] == b[j - 2] &&
          a[i - 2] == b[j - 1] &&
          before[j - 2] + 1 < d) {
        d = before[j - 2] + 1;
      }
      next[j] = d;
      if (d < best) best = d;
    }
    if (best > limit) return limit + 1;
    before = row;
    row = next;
  }
  return row[b.length] > limit ? limit + 1 : row[b.length];
}
