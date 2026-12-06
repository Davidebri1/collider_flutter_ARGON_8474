import io
p = 'lib/features/theme/premium_theme_market_view.dart'
lines = io.open(p, encoding='utf-8').read().split('\n')

def cut_method(sig):
    global lines
    i = next(k for k, l in enumerate(lines) if l.startswith(sig))
    depth = 0
    started = False
    j = i
    while j < len(lines):
        depth += lines[j].count('{') - lines[j].count('}')
        if '{' in lines[j]:
            started = True
        if started and depth == 0:
            break
        j += 1
    lines = lines[:i] + lines[j+1:]

def drop_exact(text):
    global lines
    lines = [l for l in lines if l != text]

def drop_startswith(prefix):
    global lines
    lines = [l for l in lines if not l.startswith(prefix)]

cut_method('  Future<void> _loadCategories() async {')
cut_method('  Future<void> _saveCategories() async {')
cut_method('  void _openEditCategoriesModal() {')
cut_method('  static bool _matchesTag(')
cut_method('  Widget _buildCategoryPills(')
drop_startswith('  /// A category is a tag the store')
drop_startswith('  /// into the app, so a new tag in the store')
drop_exact("  String _activeTag = 'All Themes';")
drop_exact("  static const _kCategoriesKey = 'collider_premium_categories_v1';")
drop_exact("  static const _defaultCategoryTags = ['All Themes'];")
drop_exact("  List<String> _categoryTags = List<String>.from(_defaultCategoryTags);")
drop_exact("  bool _hasSavedCategories = false;")
drop_exact("    _loadCategories();")

text = '\n'.join(lines)

pairs = [
 ("""    if (!_hasSavedCategories) {
      // The pills are the tags the store's own files carry.
      final tags = <String>{
        for (final t in all) for (final raw in t.tags) raw.trim(),
      }.where((x) => x.isNotEmpty).toList()
        ..sort();
      _categoryTags = ['All Themes', ...tags];
      if (!_categoryTags.contains(_activeTag)) _activeTag = 'All Themes';
    }
""", ''),
 ("      return matchesQ && _matchesTag(t, _activeTag);", "      return matchesQ;"),
 ("    final rawAll = WallpaperCatalog.premiumThemes;", "    final rawAll = WallpaperCatalog.themes;"),
 ("""                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: _buildCategoryPills(isMobile: true),
                  ),
""", ''),
 ("                        Flexible(child: _buildCategoryPills(isMobile: false)),\n", ''),
 ("    // The store answered and its folders are empty. An empty store is not a fault, so it gets no words.",
  "    // The market answered and the bucket is empty. An empty market is not a fault, so it gets no words."),
]
for old, new in pairs:
    assert old in text, old[:60]
    text = text.replace(old, new)

io.open(p, 'w', encoding='utf-8', newline='').write(text)
left = [l for l in text.split('\n') if 'categoryTag' in l or 'activeTag' in l or 'matchesTag' in l or 'Categories' in l]
print('leftover lines:', len(left))
for l in left[:10]:
    print('  ' + l.strip())
print('lines now', len(text.split('\n')))