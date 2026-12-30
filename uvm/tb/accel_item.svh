// One matrix-vector multiplication: result[c] = sum over r of weight[r][c] * x[r]
class accel_item extends uvm_sequence_item;
    // Stimulus
    rand bit [7:0]    weight[16];      // weight[r*4 + c]
    rand bit [7:0]    x[4];
    rand int unsigned gap;             // idle cycles before this operation
    rand int unsigned busy_start;      // extra cycles start stays high while busy
    rand int unsigned reset_after;     // 0 = no reset, N = reset N cycles after start

    // Observed by the monitor
    bit [15:0]        result[4];
    bit               aborted;         // a reset ended the operation early
    bit               saw_busy_start;

    constraint c_gap   { gap inside {[0:6]}; }
    constraint c_busy  { busy_start inside {[0:9]}; }
    constraint c_reset { soft reset_after == 0; }

    `uvm_object_utils(accel_item)

    function new(string name = "accel_item");
        super.new(name);
    endfunction

    // Reference model at full precision. The hardware keeps the low 16 bits.
    function int unsigned full_sum(int c);
        full_sum = 0;
        for (int r = 0; r < 4; r++) full_sum += int'(weight[r*4 + c]) * int'(x[r]);
    endfunction

    function string convert2string();
        return $sformatf("x=%p weight=%p result=%p", x, weight, result);
    endfunction
endclass
