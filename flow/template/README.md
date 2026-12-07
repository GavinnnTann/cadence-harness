# __TOP__

## Spec

<!-- The agent fills this in from the user's request: what the block does,
     every port (name, direction, width, meaning), timing (clock period),
     reset behaviour, and corner cases. The testbench is written from this. -->

| Port | Dir | What |
|---|---|---|
| `clk` | in | clock |
| `rst_n` | in | asynchronous reset, active low |

## Verification

<!-- How the golden model in tb/gen_vectors.py decides the right answer, and
     what tb/tb___TOP__.sv checks. -->
