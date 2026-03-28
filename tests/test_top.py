import cocotb
from cocotb.triggers import RisingEdge, Timer
from cocotb.clock import Clock

@cocotb.test()
async def test_full_system(dut):
    cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())

    # 1. Reset
    dut.rst_n.value = 0
    dut.start.value = 0
    await Timer(20, unit="ns")
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)

    # 2. Backdoor Load Weights (All 1s)
    # This sets every weight in the 4x4 grid to 1.
    all_ones_weight = 0
    for i in range(16):
        all_ones_weight |= (1 << (i * 8))
    dut.weight_buffer.ram[0].value = all_ones_weight

    # 3. Backdoor Load Inputs ([5, 0, 0, 0])
    # We put a 5 in the first row, and 0 elsewhere.
    dut.input_buffer.ram[0].value = 5 # 0x00000005
    
    # 4. Initialize other RAM slots to 0
    for i in range(1, 256):
        dut.weight_buffer.ram[i].value = 0
        dut.input_buffer.ram[i].value = 0

    # 5. Execute
    dut.start.value = 1
    await RisingEdge(dut.clk)
    dut.start.value = 0

    # 6. Wait for DONE
    while str(dut.done.value) != "1":
        await RisingEdge(dut.clk)
    
    # 7. Final Check
    res_raw = dut.result.value
    print(f"--- RESULTS ---")
    # result is 64 bits. First 16 bits is PE(3,0)
    # We use hex() to see the full bus
    print(f"Full Result Bus: {hex(res_raw)}")
    
    # Extract the first result (Column 0)
    col0_result = int(res_raw) & 0xFFFF
    print(f"Column 0 Result: {col0_result}")

    if col0_result == 5:
        print("✅ SUCCESS: Found the 5!")
    else:
        print("❌ FAILED: Still getting 0. Check waves.")