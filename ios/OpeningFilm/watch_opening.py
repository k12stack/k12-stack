"""Launches the app on a booted simulator and notes how bright the screen is while the opening plays, so a pull
request shows, in plain numbers, that the film ran and gave way to the app. Used by .github/workflows/ios.yml.
Usage: watch_opening.py SIMULATOR_ID LABEL FOLDER"""
import os, struct, subprocess, sys, time

udid, label, folder = sys.argv[1:4]
os.makedirs(folder, exist_ok=True)
subprocess.run(['xcrun', 'simctl', 'launch', udid, 'org.k12stack.app'], check=True, stdout=subprocess.DEVNULL)
began, shots = time.time(), []
while time.time() - began < 9:
    path = os.path.join(folder, f'{label}-{len(shots):02d}.png')
    at = time.time() - began
    if subprocess.run(['xcrun', 'simctl', 'io', udid, 'screenshot', path], capture_output=True).returncode == 0:
        shots.append((at, path))
    time.sleep(0.25)

def pixels(path):
    """The picture shrunk to 9 columns by 16 rows, as rows of (red, green, blue)."""
    small = path[:-4] + '.bmp'
    subprocess.run(['sips', '-z', '16', '9', '-s', 'format', 'bmp', path, '--out', small], check=True, capture_output=True)
    data = open(small, 'rb').read(); os.remove(small)
    start, = struct.unpack_from('<I', data, 10); width, height = struct.unpack_from('<ii', data, 18); depth, = struct.unpack_from('<H', data, 28)
    stride = (width * depth // 8 + 3) // 4 * 4
    rows = [[tuple(data[start + y * stride + x * depth // 8 + c] for c in (2, 1, 0)) for x in range(width)] for y in range(abs(height))]
    return rows[::-1] if height > 0 else rows

notes = []
for at, path in shots:
    rows = pixels(path); every = [p for row in rows for p in row]
    light = sum(sum(p) for p in every) / len(every) / 3
    name = rows[10][2:7]; blue = sum(p[2] - p[0] for p in every) / len(every)
    os.remove(path)     # the video next to it is the picture to keep
    notes.append(f'{at:.1f}s {light:.0f}/{sum(sum(p) for p in name) / 15:.0f}/{blue:+.0f}')
print(f'::notice title=Opening on {label}::seconds, brightness of the screen / of the name / how blue: ' + ', '.join(notes))
