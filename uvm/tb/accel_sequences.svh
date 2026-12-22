// Random data with random gaps and extra start pulses.
class accel_random_seq extends uvm_sequence #(accel_item);
    `uvm_object_utils(accel_random_seq)
    int unsigned count = 200;

    function new(string name = "accel_random_seq");
        super.new(name);
    endfunction

    task body();
        repeat (count) begin
            req = accel_item::type_id::create("req");
            start_item(req);
            if (!req.randomize()) `uvm_fatal("RAND", "randomize failed")
            finish_item(req);
        end
    endtask
endclass

// Directed data: identity weights, then every 0 / 1 / 255 fill combination.
class accel_corner_seq extends uvm_sequence #(accel_item);
    `uvm_object_utils(accel_corner_seq)

    function new(string name = "accel_corner_seq");
        super.new(name);
    endfunction

    task body();
        bit [7:0] fills[3] = '{8'd0, 8'd1, 8'd255};

        req = accel_item::type_id::create("req");
        start_item(req);
        foreach (req.weight[i]) req.weight[i] = (i % 5 == 0) ? 1 : 0;
        foreach (req.x[r])      req.x[r]      = 8'(5 + r);
        finish_item(req);

        foreach (fills[w]) foreach (fills[v]) begin
            req = accel_item::type_id::create("req");
            start_item(req);
            foreach (req.weight[i]) req.weight[i] = fills[w];
            foreach (req.x[r])      req.x[r]      = fills[v];
            finish_item(req);
        end
    endtask
endclass

// Resets in the middle of an operation, each followed by a normal operation.
class accel_reset_seq extends uvm_sequence #(accel_item);
    `uvm_object_utils(accel_reset_seq)

    function new(string name = "accel_reset_seq");
        super.new(name);
    endfunction

    task body();
        for (int n = 1; n <= 9; n++) begin
            req = accel_item::type_id::create("req");
            start_item(req);
            if (!req.randomize() with { reset_after == n; busy_start == 0; })
                `uvm_fatal("RAND", "randomize failed")
            finish_item(req);

            req = accel_item::type_id::create("req");
            start_item(req);
            if (!req.randomize()) `uvm_fatal("RAND", "randomize failed")
            finish_item(req);
        end
    endtask
endclass
