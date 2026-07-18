// Roadmap #48 (-t null <-> vvp codegen parity):
// `force` / `release` of a single word of a VARIABLE (unpacked) array used to
// elaborate (and pass `-t null` / stub / vlog95) but FAIL vvp code generation
// with "sorry: cannot %force/vec4 to the word of a variable array". A variable
// array word has no per-word functor, so the vvp target now forces it through
// the array-indexed %force/vec4/a opcode: the forced value is stored and the
// word is LOCKED against subsequent procedural writes until it is released.
//
// This test checks all three: the force takes effect, the lock holds against a
// procedural write, and the release restores normal writes.

module test;

  reg [7:0] arr [0:3];
  reg       ok;

  initial begin
    ok = 1'b1;

    arr[1] = 8'h00;

    force arr[1] = 8'hAA;          // force a word of a variable array
    #1;
    if (arr[1] !== 8'hAA) begin
      $display("FAILED -- force did not take effect: arr[1]=%h", arr[1]);
      ok = 1'b0;
    end

    arr[1] = 8'h11;               // procedural write while FORCED -> ignored
    #1;
    if (arr[1] !== 8'hAA) begin
      $display("FAILED -- force lock leaked: arr[1]=%h", arr[1]);
      ok = 1'b0;
    end

    release arr[1];              // release the force
    arr[1] = 8'h22;             // a normal write must now take effect
    #1;
    if (arr[1] !== 8'h22) begin
      $display("FAILED -- release did not restore writes: arr[1]=%h", arr[1]);
      ok = 1'b0;
    end

    // an untouched neighbouring word must be unaffected throughout
    arr[2] = 8'h5A;
    #1;
    if (arr[2] !== 8'h5A) begin
      $display("FAILED -- neighbouring word disturbed: arr[2]=%h", arr[2]);
      ok = 1'b0;
    end

    if (ok) $display("PASSED");
    $finish;
  end

endmodule
