# Calculator

Our `/System/Applications/Calculator.app` (`com.apple.calculator`, 12.0): the Basic mode of the macOS 26 Calculator.

* **Window**: 230 x 408, the glass-dark window of the original (corner radius 26, traffic lights inset by 10), round buttons 48 x 48 on a 54 point grid (digits `72 73 74`, functions `114 116 117`, operators orange `255 146 0`, window `36 38 39`: read from the original's pixels), the display above them (the typed expression, then the result with the "Last Expression" line above it), the two toolbar controls (sidebar, mode).  The accessibility tree of the window's buttons and toolbar equals the original's in position and size (`test/shot.sh`, the tree is printed by the harness).
* **Behaviour** (`test/behaviour.js` types sequences into both programs and prints their displays): the expression is shown as it is typed (`7+5`), `=` shows the result and the expression above it (`7+5` over `12`), `=` again repeats the last operation (`2×3` `=` `=` is 18), operators in a row replace each other, `%` is hundredths (of the sum before it after + or -), division by zero shows `Undefined`, numbers carry thousands separators and up to 8 decimals (View > Decimal Places), 15 digits can be typed.  The sequences equal the original's, except those where the System Events keystrokes dropped keys in either program.
* **Menus**: the titles, order and shortcuts of the original (`test/menu-reference.txt`: Calculator, Edit, View, Window, Help); View's Basic / Scientific / Programmer, Convert, RPN Mode, Math Notes, Show History are listed and do nothing yet.

    sh build.sh OUTDIR     # macOS

Not done: Scientific and Programmer, Convert, RPN, Math Notes, the history sidebar, the exact interior shading of the glass buttons (about 10 % of the pixels of the window differ), key press animation, Services, other languages.
