// Check the non-blocking event trigger (->>).
//
// Three things are covered here, because all three have to work before the
// test can print PASSED:
//
//   1. The event `e` is referenced ONLY by non-blocking triggers. A dangling-
//      event check that counts waits/triggers/expressions but forgets the
//      non-blocking trigger list scores this event as unreferenced, deletes
//      it, and code generation then works on a freed event.
//   2. Code generation has to emit the trigger rather than reject `->>`.
//   3. The trigger has to reach the processes waiting on the event, and the
//      delayed form `->> #delay` has to fire at the delayed time, not
//      immediately.
//
// Timing: `->> e` at time 0 delivers in the non-blocking region of time 0.
// `->> #3 e` issued at time 1 delivers at time 4. So the waiting process runs
// exactly twice, and the second run is at time 4.

module nb_event_trigger;

   event   e;
   integer hits = 0;
   time    last_hit;

   always @(e) begin
      hits = hits + 1;
      last_hit = $time;
   end

   initial begin
      ->> e;
      #1 ->> #3 e;
      #10;
      if (hits === 2 && last_hit === 4)
	$display("PASSED");
      else
	$display("FAILED -- expected 2 triggers with the last at time 4, got %0d trigger(s) with the last at time %0t",
		 hits, last_hit);
      $finish(0);
   end

endmodule
