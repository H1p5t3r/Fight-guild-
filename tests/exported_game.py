"""Run the host OS release PCK from outside the project, so source resources cannot hide missing exports."""
from pathlib import Path
import os
import subprocess
import tempfile
import zipfile

root = Path(__file__).resolve().parents[1]
platform = 'Windows' if os.name == 'nt' else 'Linux'
environment = dict(os.environ)
with tempfile.TemporaryDirectory(prefix='fight-guild-export-') as cwd:
    for key in ('XDG_CACHE_HOME', 'XDG_DATA_HOME', 'XDG_CONFIG_HOME', 'APPDATA', 'LOCALAPPDATA'):
        environment[key] = str(Path(cwd) / key)
        Path(environment[key]).mkdir()
    with zipfile.ZipFile(root / f'build/ProjectG-{platform}.zip') as archive:
        archive.extractall(cwd)
    executable = Path(cwd) / 'ProjectG' / ('ProjectG.exe' if os.name == 'nt' else 'ProjectG.x86_64')
    executable.chmod(0o755)
    result = subprocess.run([str(executable), '--headless', '--', '--test', '--verify-build', '--review', '--block-review'], cwd=cwd, env=environment,
                            text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=240)
print(result.stdout, end='')
assert result.returncode == 0 and 'ERROR:' not in result.stdout and 'Godot menu flows: 0 failures' in result.stdout and 'Godot playable scene: 0 failures' in result.stdout, 'Packaged gameplay smoke test failed'
print(f'PASS exported {platform} game, menu flows, connection recovery, Momentum/FD, six fighters and guard-break sprite review')
