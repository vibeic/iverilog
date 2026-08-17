// Check the non-blocking event trigger (->>).
//
// Everything below has to work before the test can print PASSED:
//
//   1. `unobserved` is referenced ONLY by a non-blocking trigger. A dangling-
//      event check that counts waits/triggers/expressions but forgets the
//      non-blocking trigger list scores this event as unreferenced, deletes
//      it, and code generation then works on a freed event.
//   2. Code generation has to emit the trigger rather than reject `->>`.
//   3. The trigger has to reach the processes waiting on the event, and the
//      delayed form `->> #delay` has to fire at the delayed time, not
//      immediately.
//   4. `->>` is non-blocking: the immediate trigger fires in the NBA region,
//      so it must NOT have been observed by the time the next statement runs.
//   5. Triggering an event with static lifetime from an automatic scope stays
//      legal -- only automatically allocated events are rejected.
//
// Timing: `->> e` at time 0 delivers in the non-blocking region of time 0.
// `->> #3 e` issued at time 1 delivers at time 4. So the waiting process runs
// exactly twice, and the second run is at time 4.

module nb_event_trigger;

   event   e;
   event   unobserved;
   integer hits = 0;
   integer immediate_was_deferred = 0;
   time    last_hit;

   task automatic trigger_static_event;
      ->> e;
   endtask

   always @(e) begin
      hits = hits + 1;
      last_hit = $time;
   end

   initial begin
      ->> unobserved;
      trigger_static_event();
      immediate_was_deferred = (hits === 0);
      #1 ->> #3 e;
      #10;
      if (immediate_was_deferred && hits === 2 && last_hit === 4)
	$display("PASSED");
      else
	$display("FAILED -- deferred=%0d, expected 2 triggers with the last at time 4, got %0d trigger(s) with the last at time %0t",
		 immediate_was_deferred, hits, last_hit);
      $finish(0);
   end

endmodule
