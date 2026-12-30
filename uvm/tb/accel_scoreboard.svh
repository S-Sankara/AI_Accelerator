class accel_scoreboard extends uvm_subscriber #(accel_item);
    `uvm_component_utils(accel_scoreboard)
    int unsigned checked, aborted, overflowed;
    int unsigned column_errors[4];

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void write(accel_item t);
        bit overflow = 0;
        if (t.aborted) begin
            aborted++;
            return;
        end
        checked++;
        for (int c = 0; c < 4; c++) begin
            int unsigned full = t.full_sum(c);
            if (full > 16'hFFFF) overflow = 1;
            if (t.result[c] !== full[15:0]) begin
                column_errors[c]++;
                `uvm_error("MISMATCH", $sformatf("operation %0d column %0d: expected %0d, got %0d",
                                                 checked, c, full[15:0], t.result[c]))
            end
        end
        if (overflow) overflowed++;
    endfunction

    function void report_phase(uvm_phase phase);
        if (checked == 0) `uvm_error("EMPTY", "no operation was checked")
        `uvm_info("SCOREBOARD", $sformatf(
            "checked=%0d aborted_by_reset=%0d overflowed_16_bits=%0d errors_per_column=%0d/%0d/%0d/%0d",
            checked, aborted, overflowed,
            column_errors[0], column_errors[1], column_errors[2], column_errors[3]), UVM_NONE)
    endfunction
endclass
