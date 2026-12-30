"""Configure Edge Mist touchpad gestures while keeping other input settings."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

START = '-- Edge Mist horizontal bindings (begin)'
END = '-- Edge Mist horizontal bindings (end)'
LUA = Path(__file__).with_name('natural.lua').read_text()
FLOAT_LUA = Path(__file__).with_name('float-up.lua').read_text()
FLOAT_START = '-- Edge Mist float up (begin)'
FLOAT_END = '-- Edge Mist float up (end)'


def edit(text, remove=False, float_up=False):
    block = FLOAT_LUA if float_up else LUA
    for start, end, body in ((START, END, LUA), (FLOAT_START, FLOAT_END, FLOAT_LUA)):
        if text.count(start) != text.count(end) or text.count(start) > 1:
            raise ValueError('Check the Edge Mist markers in input.lua')
        if start in text and body not in text:
            raise ValueError('Check the modified Edge Mist block in input.lua')
    if remove:
        return text.replace(block, '', 1)
    if block in text:
        return text
    other = text.replace(LUA, '').replace(FLOAT_LUA, '')
    if any('hl.gesture' in line for line in other.splitlines() if not line.lstrip().startswith('--')):
        raise ValueError('Existing gesture overrides. Review the bindings before setting them up manually.')
    return text + block


def replace_config(config, expected, replacement):
    """Stage beside the resolved target so the final rename is atomic."""
    staged = tempfile.NamedTemporaryFile(dir=config.parent, prefix='.edge-mist-', delete=False)
    path = Path(staged.name)
    try:
        with staged:
            staged.write(replacement)
            staged.flush()
            shutil.copymode(config, path)
            os.fsync(staged.fileno())
        if config.read_bytes() != expected:
            return False
        os.replace(path, config)
        return True
    finally:
        path.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--remove', action='store_true')
    parser.add_argument('--float-up', action='store_true', help='Manage only four-finger up')
    args = parser.parse_args()
    config = (Path.home()/'.config/hypr/input.lua').resolve(strict=True)
    original = config.read_bytes()
    updated = edit(original.decode(), args.remove, args.float_up)
    if args.remove and not args.float_up:
        updated = edit(updated, remove=True, float_up=True)
    updated = updated.encode()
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
    if not replace_config(config, original, updated):
        raise ValueError('Input settings changed during setup')
    try:
        check()
    except Exception:
        if replace_config(config, updated, original):
            check()
        raise

if __name__ == '__main__':
    main()
