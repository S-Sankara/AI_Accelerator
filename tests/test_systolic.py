import cocotb
from cocotb.triggers import RisingEdge, Timer
from cocotb.clock import Clock

def to_flat_int(data_list, width):
    flat_val = 0
    for i, val in enumerate(data_list):
        flat_val |= (int(val) & ((1 << width) - 1)) << (i * width)
    return flat_val

@cocotb.test()
async def test_matrix_mul(dut):
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())

    # Reset
    dut.rst_n.value = 0
    dut.en.value = 0
    dut.load_weight.value = 0
    await Timer(20, units="ns")
    dut.rst_n.value = 1
    dut.en.value = 1
    await RisingEdge(dut.clk)

    # 1. Load Weights (Identity Matrix)
    weights = [1,0,0,0, 0,1,0,0, 0,0,1,0, 0,0,0,1]
    dut.weight_flat.value = to_flat_int(weights, 8)
    dut.load_weight.value = 1
    await RisingEdge(dut.clk)
    dut.load_weight.value = 0
    await RisingEdge(dut.clk)

    # 2. Feed Inputs (Diagonal test)
    # Row 0 starts immediately, Row 1 delayed by 1, etc.
    inputs = [
        [5, 0, 0, 0, 0, 0, 0], 
        [0, 6, 0, 0, 0, 0, 0], 
        [0, 0, 7, 0, 0, 0, 0], 
        [0, 0, 0, 8, 0, 0, 0]  
    ]

    for t in range(7):
        cycle_in = [inputs[0][t], inputs[1][t], inputs[2][t], inputs[3][t]]
        dut.xin_flat.value = to_flat_int(cycle_in, 8)
        await RisingEdge(dut.clk)

    for _ in range(10):
        await RisingEdge(dut.clk)
        print(f"Result Output: {hex(dut.pout_flat.value)}")