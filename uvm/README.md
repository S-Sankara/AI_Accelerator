# UVM testbench for the systolic-array accelerator

Checks `top.sv` (controller, two SRAMs and the 4x4 array) against a reference model:
`result[c] = sum over r of weight[r][c] * x[r]`.

```
sequence -> sequencer -> driver -> accel_if -> DUT (top.sv) <- bound assertions (accel_sva)
                                      |
                                   monitor -> scoreboard (reference model)
                                          \-> coverage
```

| File in `tb/` | Job |
|---|---|
| `accel_if.sv` | Pins, clocking blocks, and a back door into the SRAMs, which have no write port |
| `accel_item.svh` | One operation: random weights, inputs, gap, extra start pulses, optional reset |
| `accel_sequences.svh` | Corner, random and reset stimulus |
| `accel_driver.svh` | Loads the memories, pulses start, waits for done |
| `accel_monitor.svh` | Rebuilds each operation from the pins, without asking the driver |
| `accel_scoreboard.svh` | Compares each column with the reference model |
| `accel_coverage.svh` | Functional coverage |
| `accel_env.svh`, `accel_tests.svh` | Agent, environment and tests |
| `accel_sva.sv` | Assertions, bound to `top` so the RTL stays untouched |

## Verification plan

| Feature | Stimulus | Check | Coverage |
|---|---|---|---|
| Matrix-vector result | corner, random | scoreboard, every column | input and weight value classes, crossed |
| 16-bit result wraps | all-255 data, random | scoreboard, modulo 2^16 | each column with and without wrap |
| Start to done takes 3N+1 = 13 cycles | all | `a_start_to_done` | |
| done lasts one cycle, result holds afterwards | all | `a_done_one_cycle`, `a_result_holds` | |
| Weights load only while enabled | all | `a_load_needs_enable` | |
| start while busy is ignored | random | scoreboard, `a_start_to_done` | `cp_busy_start`, `c_start_while_busy` |
| Reset during an operation | reset test, 1 to 9 cycles after start drops | `a_reset_clears`, next operation is correct | `cp_aborted` |
| Old data does not leak into the next operation | all | scoreboard | `cp_gap` |

## What it found

**Fixed: columns 2 and 3 were wrong.** The controller left COMPUTE after 5 enabled cycles.
Column `c` needs `c + 4`, so the last column needs 7 (`2N-1`). With all weights 1 and
`x = 5,6,7,8`, the first operation after reset gave `26 26 21 15` instead of `26 26 26 26`.
The original cocotb test passed because it only checks column 0. The fix changes the exit count
in `controller.sv` from `2N` to `3N-2`, which adds two cycles per operation.
The address registers also had no reset value, so they now reset to 0.

**Open, a design decision: results can overflow.** Four products of 8-bit values need 18 bits and
`result` keeps 16 bits per column. The reference model wraps the same way, so this is not flagged as an error.

## Results (Verilator 5.054, UVM 2020-3.2, `accel_full_test`, seed 1)

| | Original RTL | Fixed RTL |
|---|---|---|
| Operations checked | 219 | 219 |
| Wrong results in column 0 / 1 / 2 / 3 | 0 / 0 / 214 / 215 | 0 / 0 / 0 / 0 |
| Assertion failures | 219 (the latency check) | 0 |
| Functional coverage | 100% | 100% |

- 4 more random runs of 2,000 operations each (seeds 2 to 5) pass on the fixed RTL.
- Line coverage of `controller.sv` and `processing_element.sv` is 27 of 27 points.
- Seven behaviour-changing bugs were injected into the RTL one at a time, and all seven were detected.

100% means every bin defined in `accel_coverage.svh` was hit, not that the design is proven correct.
Not covered: memory addresses other than 0 (the controller never uses them), array sizes other than 4,
and a start in the same cycle as done.

## Run it

Needs Verilator (5.054 was used) and `z3`, which Verilator calls to solve the random constraints.

```
git clone --depth 1 -b uvm-2020-3.2 https://github.com/chipsalliance/uvm-verilator
make                                            # build, then run all four tests
make run TEST=accel_random_test SEED=7 COUNT=1000
```

For a commercial simulator, `make playground` writes `playground/design.sv` and `playground/testbench.sv`.
Paste them into https://www.edaplayground.com, choose UVM 1.2 and a simulator, and add the run option
`+UVM_TESTNAME=accel_full_test`. This has not been tried on a commercial simulator yet.
