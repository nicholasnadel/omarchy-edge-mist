"""Opt in to Edge Mist's horizontal controls while keeping other input settings."""
import argparse
from pathlib import Path
import shutil
import subprocess
import tempfile

START = '-- Edge Mist horizontal bindings (begin)'
END = '-- Edge Mist horizontal bindings (end)'
LUA = Path(__file__).with_name('natural.lua').read_text()


def edit(text, remove=False):
    if text.count(START) != text.count(END) or text.count(START) > 1:
        raise ValueError('Check the Edge Mist markers in input.lua')
    if START in text:
        before, after = text.split(START)
        if END not in after:
            raise ValueError('Misplaced end marker')
        text = before.removesuffix('\n') + after.split(END)[1].removeprefix('\n')
    if remove:
        return text
    if any('hl.gesture' in line for line in text.splitlines() if not line.lstrip().startswith('--')):
        raise ValueError('Existing gesture overrides. Merge natural.lua manually after reviewing input.lua.')
    return text + LUA


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--remove', action='store_true')
    args = parser.parse_args()
    config = (Path.home()/'.config/hypr/input.lua').resolve(strict=True)
    original = config.read_text()
    updated = edit(original, args.remove)
    if updated == original:
        return
    def check():
        subprocess.run(['hyprctl', 'reload'], check=True)
        import time
        time.sleep(.5)
        if subprocess.check_output(['hyprctl','configerrors'],text=True).strip():
            raise RuntimeError('Check hyprctl configerrors')
    check()
    base = Path.home()/'.local/state/omarchy/backups'
    base.mkdir(parents=True,exist_ok=True)
    backup = Path(tempfile.mkdtemp(dir=base, prefix='edge-mist-'))/'input.lua'
    shutil.copy2(config,backup)
    print('Saved',backup)
    if config.read_text() != original:
        raise ValueError('Input settings changed during setup')
    config.write_text(updated)
    try:
        check()
    except Exception:
        if config.read_text() == updated:
            shutil.copy2(backup,config)
            check()
        raise

if __name__ == '__main__':
    main()
