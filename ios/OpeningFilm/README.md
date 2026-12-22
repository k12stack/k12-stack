# The opening film

The five seconds the iPhone and iPad app plays when it opens, made in Blender from K12 Stack's own mark. Nothing in
it is stock or borrowed: the shapes, the light and the letters are all built by `scene.py`.

What it says, in order:

1. **Loose blocks.** Seventeen separate glass blocks, one for each live stack: the separate systems a district runs today.
2. **One stack.** They lock into the three panes of the K12 Stack mark, and one core of light runs up through them.
3. **The district's own ground.** Light runs out along circuit lines over the ground the stack stands on.
4. **Students on top.** Five figures, kindergarten to graduate, stand on the systems. Invest in students, not systems.
5. **The name.** K12 Stack rises, from the same outlines as the website and the app icon.

## Making it again

It needs Python 3.13 with Blender's own package, and ffmpeg. No Mac and no graphics card.

    python3 -m pip install bpy==5.3.1 numpy opencv-python-headless openexr
    python3 scene.py --out master --range 0 150 --scale 75 --samples 12     # about 80 minutes on four processor cores
    python3 grade.py master graded 1080 1920                                # glow, tone, a little grain
    bash encode.sh graded ../K12Stack/Resources                             # the film and the still picture

For a quick look, `python3 scene.py --out look --frames 0,40,60,80,149 --scale 30 --samples 8` renders five pictures
in about a minute. `--save opening.blend` also writes a file that opens in Blender.

The count of blocks is a detail for people who look closely, and nothing on screen states it. If a stack is added,
change `LAYOUT` in `scene.py` when the film is next made.

How the app plays it is in `K12Stack/Views/OpeningFilmView.swift`, and its timing in `K12StackCore/Opening.swift`.
