
create a command line interface called tyler in swift:

it positions and sizes the active window given its arguments:

--orient: accepts L, M or R
--cycle: [0.2,0.5,1]

the logic:
"L" means snap to the left side of the screen, "M" the middle of the screen and "R" the right of the screen.
the cycle value is the ratio of the full screen width.

running the script:

tyler --orient L --cycle [0.2,0.5,1]

will size the current active screen depending on the current width of that screen.
Pseudo python code example of the tiling logic:

```python
current_ratio = round(current_ratio, 3)

if current_ratio < 0.2:
    new_ratio=0.2
if current_ratio == 0.2:
    new_ratio=0.5  # the next one on the provided cycle arg.
if 0.2 < current_ratio < 0.5:
    new_ratio=0.5
if current_ratio == 0.5:
    new_ratio = 1  # the next one on the provided cycle arg.
if 0.5 < current_ratio < 1:
    new_ratio = 1
if current_ratio == 1:
    new_ratio = 0.2  # 1 is the end of the list, so we start at the first entry again.

```


