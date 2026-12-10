"""Package native builds and an editable Godot project; never include caches or user saves."""
from pathlib import Path
import hashlib
import sys
import subprocess
import zipfile

root = Path(__file__).resolve().parents[1]
target = sys.argv[1] if len(sys.argv) > 1 else 'all'
if target in ('all', 'Windows'):
    subprocess.run([sys.executable, str(root / 'scripts/windows-core.py'), 'check'], check=True)
notices = list((root / 'licenses').glob('*'))
packages = []
for platform in (['Linux', 'Windows'] if target == 'all' else [target]):
    source = root / 'build' / ('godot-' + platform.lower())
    output = root / 'build' / ('ProjectG-' + platform + '.zip')
    files = ['ProjectG.pck', 'ProjectG.x86_64', 'libfight_core.linux.template_release.x86_64.so'] if platform == 'Linux' else ['ProjectG.pck', 'ProjectG.exe', 'libfight_core.windows.template_release.x86_64.dll']
    with zipfile.ZipFile(output, 'w', zipfile.ZIP_DEFLATED) as archive:
        for name in files:
            archive.write(source / name, 'ProjectG/' + name)
        archive.write(root / 'docs/play-native.md', 'ProjectG/START-HERE.md')
        archive.write(root / 'docs/momentum-defense.md', 'ProjectG/momentum-defense.md')
        archive.write(root / 'docs/combat-feedback.md', 'ProjectG/combat-feedback.md')
        archive.write(root / 'docs/fighter-music.md', 'ProjectG/fighter-music.md')
        archive.write(root / 'docs/foreground-order.md', 'ProjectG/foreground-order.md')
        archive.write(root / 'docs/combat-tuning.md', 'ProjectG/combat-tuning.md')
        archive.write(root / 'docs/training-lab.md', 'ProjectG/training-lab.md')
        archive.write(root / 'docs/recovery-and-walls.md', 'ProjectG/recovery-and-walls.md')
        archive.write(root / 'docs/recovery-art.md', 'ProjectG/recovery-art.md')
        archive.write(root / 'docs/stage-art.md', 'ProjectG/stage-art.md')
        archive.write(root / 'docs/research/strive-camera-framing-2026-11-16.md', 'ProjectG/research/strive-camera-framing-2026-11-16.md')
        archive.write(root / 'docs/signature-moves.md', 'ProjectG/signature-moves.md')
        archive.write(root / 'docs/air-dash-pause.md', 'ProjectG/air-dash-pause.md')
        archive.write(root / 'docs/startup-rules.md', 'ProjectG/startup-rules.md')
        archive.write(root / 'docs/collision-rules.md', 'ProjectG/collision-rules.md')
        archive.write(root / 'docs/move-workshop.md', 'ProjectG/move-workshop.md')
        archive.write(root / 'docs/move-stats.md', 'ProjectG/move-stats.md')
        archive.write(root / 'docs/tapper-design.md', 'ProjectG/tapper-design.md')
        archive.write(root / 'docs/smoke-design.md', 'ProjectG/smoke-design.md')
        archive.write(root / 'docs/smoke-attacks.md', 'ProjectG/smoke-attacks.md')
        archive.write(root / 'docs/menu-flow.md', 'ProjectG/menu-flow.md')
        archive.write(root / 'docs/menu-style.md', 'ProjectG/menu-style.md')
        for file in notices: archive.write(file, 'ProjectG/licenses/' + file.name)
    packages.append(output)

output = root / 'build/ProjectG-Godot-project.zip'
with zipfile.ZipFile(output, 'w', zipfile.ZIP_DEFLATED) as archive:
    for file in sorted((root / 'godot').rglob('*')):
        if file.is_file() and '.godot' not in file.parts:
            archive.write(file, 'ProjectG-Godot/godot/' + str(file.relative_to(root / 'godot')))
    for file in [root / 'README.md', *sorted((root / 'docs').rglob('*.md')), *notices]:
        archive.write(file, 'ProjectG-Godot/' + str(file.relative_to(root)))
    # Include editable core/build sources, excluding compiler intermediates and caches.
    paths = subprocess.check_output(['git', 'ls-files', '-z', 'core', 'native', 'scripts', 'tests', 'web', 'art/ui-stock', 'art/ui/main-event', 'art/stages', 'art/audio', 'references/menu-style', 'references/frame-data', '.github', 'package.json', 'package-lock.json', '.gitignore'], cwd=root).decode().split('\0')
    for path in filter(None, paths):
        archive.write(root / path, 'ProjectG-Godot/' + path)
packages.append(output)
for file in packages:
    with file.open('rb') as stream:
        checksum = hashlib.file_digest(stream, 'sha256').hexdigest()
    print(file.name, file.stat().st_size, 'bytes', checksum)
