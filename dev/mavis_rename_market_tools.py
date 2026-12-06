import io, os, shutil

if os.path.isdir('dev/mavis_store_check'):
    shutil.move('dev/mavis_store_check', 'dev/mavis_market_check')
    p = 'dev/mavis_market_check/pubspec.yaml'
    t = io.open(p, encoding='utf-8').read().replace('name: mavis_store_check', 'name: mavis_market_check')
    t = t.replace('description: Runs the store reader with no Flutter and no build hooks.',
                  'description: Runs the market reader with no Flutter and no build hooks.')
    io.open(p, 'w', encoding='utf-8', newline='').write(t)

if os.path.exists('dev/mavis_check_store_rule.mjs'):
    shutil.move('dev/mavis_check_store_rule.mjs', 'dev/mavis_check_market_rule.mjs')

for p in ['dev/mavis_check_market_rule.mjs', 'dev/mavis_market_check/check.dart']:
    if os.path.exists(p):
        t = io.open(p, encoding='utf-8').read()
        t = t.replace('mavis_check_store_rule.mjs', 'mavis_check_market_rule.mjs')
        t = t.replace("Runs the store reader outside the app's package", "Runs the market reader outside the app's package")
        io.open(p, 'w', encoding='utf-8', newline='').write(t)

print('renamed')