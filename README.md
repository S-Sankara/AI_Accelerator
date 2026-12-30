# 4x4 Systolic Array AI Accelerator with a UVM Testbench

A small hardware accelerator, written in SystemVerilog, that multiplies a 4x4 matrix by a vector. This is the basic operation inside a neural network layer. The project has two parts:

- **The design** (`rtl/`): the accelerator, with an OpenLane configuration for the SkyWater 130nm process.
- **The verification** (`uvm/`): a UVM testbench that checks the design with random and corner-case data. It found a real bug, which is now fixed.

## What it computes

The accelerator takes 16 weights and 4 inputs, all 8-bit unsigned, and produces 4 results:

```
result[column] = weight[0][column] * x[0]
               + weight[1][column] * x[1]
               + weight[2][column] * x[2]
               + weight[3][column] * x[3]
```

For example, if every weight is 1 and `x = 5, 6, 7, 8`, every result is `5 + 6 + 7 + 8 = 26`.

## How it works

```mermaid
flowchart LR
    start([start]) --> C[Controller]
    C --> W[Weight memory]
    C --> I[Input memory]
    C --> A[4x4 systolic array]
    W --> A
    I --> A
    A --> result([4 results])
    C --> done([done])
```

The array is a grid of 16 identical processing elements (PEs). Each PE stores one weight. On every clock cycle it multiplies its input by that weight and adds the sum coming from above.

```
          col 0   col 1   col 2   col 3
x[0] -->   PE  -->  PE  -->  PE  -->  PE
           |        |        |        |
x[1] -->   PE  -->  PE  -->  PE  -->  PE
           |        |        |        |
x[2] -->   PE  -->  PE  -->  PE  -->  PE
           |        |        |        |
x[3] -->   PE  -->  PE  -->  PE  -->  PE
           v        v        v        v
        result0  result1  result2  result3
```

Inputs move right and sums move down. The controller runs each operation in four states:

1. **IDLE**: wait for `start`.
2. **LOAD**: store the weights in the PEs.
3. **COMPUTE**: hold the inputs steady until every column has its full sum.
4. **FINISH**: raise `done` for one cycle. The results are ready.

`done` arrives 13 clock cycles after `start`.

## How it is verified

UVM (Universal Verification Methodology) is the standard way to build reusable testbenches in the chip industry.

```mermaid
flowchart LR
    S[Sequences] --> D[Driver]
    D --> DUT[Accelerator]
    DUT --> M[Monitor]
    M --> SB[Scoreboard]
    M --> COV[Coverage]
    SVA[Assertions] -.-> DUT
```

| Part | What it does |
|---|---|
| Sequences | Create the test data: random values, corner cases, and resets in the middle of an operation |
| Driver | Loads the memories and pulses `start` |
| Monitor | Watches the pins and records each operation |
| Scoreboard | Calculates the correct answer and compares all four columns |
| Assertions | Check timing rules, such as `done` arriving on time and lasting one cycle |
| Coverage | Measures which planned cases were actually tested |

### The bug it found

The controller left COMPUTE two cycles too early, so columns 2 and 3 were read before their sums were complete. With the example above, the first run gave `26, 26, 21, 15` instead of `26, 26, 26, 26`. The earlier cocotb test missed this because it only checks column 0.

| 219 operations | Before the fix | After the fix |
|---|---|---|
| Wrong results in column 0 / 1 / 2 / 3 | 0 / 0 / 214 / 215 | 0 / 0 / 0 / 0 |
| Functional coverage | 100% | 100% |

Another 8,000 random operations also pass after the fix. These results come from Verilator 5.054. The verification plan and full results are in [uvm/README.md](uvm/README.md).

## Run it

**UVM testbench.** Needs [Verilator](https://verilator.org) (5.054 was used) and `z3`.

```
cd uvm
git clone --depth 1 -b uvm-2020-3.2 https://github.com/chipsalliance/uvm-verilator
make
```

The first build takes a few minutes. Each of the four tests should end with a line that starts with `PASS`.

**Quick cocotb test.** Needs [Icarus Verilog](https://steveicarus.github.io/iverilog/) and cocotb (`pip install cocotb==2.0.1`). From the top folder:

```
make clean
make
```

It runs one operation and prints the result of column 0, which should be 5.

## Folders

| Path | Contents |
|---|---|
| `rtl/` | The design: `top`, `controller`, `systolic_array`, `processing_element`, `sram` |
| `uvm/` | The UVM testbench, plus two flat files for EDA Playground |
| `tests/` | The cocotb tests |
| `config.json` | OpenLane settings for SkyWater 130nm |

## Known limits

- A column sum can need 18 bits, but each result has 16. Larger sums wrap around.
- The memories have no write port, so the testbenches load them directly in simulation.
- The controller only uses memory address 0, so it handles one matrix and one vector at a time.
- The chip layout was made before the controller fix, so OpenLane needs to be run again.
- The testbench has not been run on a commercial simulator yet.
