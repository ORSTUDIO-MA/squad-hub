import json, re, shutil, sys

def read(p): return open(p, encoding='utf-8').read()
def write(p, s): open(p, 'w', encoding='utf-8').write(s)

if sys.argv[1] == 'assets':
    s = read('pubspec.yaml')
    old = '  uses-material-design: true\n'
    assert old in s
    fonts = '  fonts:\n    - family: Tajawal\n      fonts:\n' + ''.join(
        f'        - asset: fonts/Tajawal-{n}.ttf\n          weight: {w}\n'
        for n, w in [('Regular', 400), ('Medium', 500), ('Bold', 700), ('ExtraBold', 800), ('Black', 900)])
    write('pubspec.yaml', s.replace(old, old + '  assets:\n    - assets/\n    - assets/i/\n' + fonts, 1))
else:
    for n in ['Icon-192', 'Icon-512', 'Icon-maskable-192', 'Icon-maskable-512']:
        shutil.copy(f'webx/{n}.png', f'build/web/icons/{n}.png')
    shutil.copy('webx/favicon.png', 'build/web/favicon.png')
    shutil.copy('assets/logo.png', 'build/web/splash.png')
    m = json.loads(read('build/web/manifest.json'))
    m.update(name='Squad Hub', short_name='Squad Hub', background_color='#07061C', theme_color='#07061C')
    write('build/web/manifest.json', json.dumps(m, ensure_ascii=False))
    splash = '''<style>html,body{background:#07061C}#sp{position:fixed;inset:0;display:flex;align-items:center;justify-content:center}#sp img{width:160px;height:160px}</style>
<div id="sp"><img src="splash.png" alt="Squad Hub"></div>
<script>addEventListener('flutter-first-frame',function(){var e=document.getElementById('sp');if(e)e.remove()});</script>
'''
    s = read('build/web/index.html').replace('content="squad_hub"', 'content="Squad Hub"').replace('<title>squad_hub</title>', '<title>Squad Hub</title>')
    i = s.index('>', s.index('<body')) + 1
    write('build/web/index.html', s[:i] + '\n' + splash + s[i:])

    # رابط جديد لكل نسخة باش المتصفح ما يستعملش الكاش القديم
    import os
    v = os.environ.get('GITHUB_SHA', '0')[:8]
    b = read('build/web/flutter_bootstrap.js').replace('"main.dart.js"', f'"main.dart.js?v={v}"')
    # بلا service worker: كان كيتسجل ويتمسح فكل دخلة وكيعطل الفتح
    b, n = re.subn(r'serviceWorkerSettings:\s*\{[^{}]*\},?', '', b)
    print('service worker settings removed:', n)
    write('build/web/flutter_bootstrap.js', b)
    h = read('build/web/index.html').replace('src="flutter_bootstrap.js"', f'src="flutter_bootstrap.js?v={v}"')
    write('build/web/index.html', h)
