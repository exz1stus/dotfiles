-- keyshare: share one game window with a friend (keyshare --help). While a friend plays,
-- this pauses / resumes their keys without leaving the game.
local def = Actions.group("keyshare")
def{ "keyshare.start", "keyshare: open the host (control page)", nil, cmd = BIN .. "keyshare", term = true }
def{ "keyshare.input", "keyshare: pause / resume the friend's keys", "SUPER + F12", cmd = BIN .. "keyshare ctl input-toggle" }
def{ "keyshare.kick",  "keyshare: disconnect the friend", "SUPER + SHIFT + F12", cmd = BIN .. "keyshare ctl kick" }
