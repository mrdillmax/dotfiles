-- Optional: lid switch safety (lid module; laptop hosts only).
-- Disable the internal panel only when another monitor is active, otherwise
-- suspend. Opening the lid always restores the internal panel.
hl.bind("switch:on:Lid Switch", hl.dsp.exec_cmd("lid-handler.sh closed"))
hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd("lid-handler.sh open"))
